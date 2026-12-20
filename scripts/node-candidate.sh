#!/usr/bin/env bash
# Run only from a verified Actions archive on an existing production installation.
set -euo pipefail
umask 077
cd "$(dirname "$0")"
case "${1:-}" in
  --check|--install|--rollback) ;;
  *) echo 'Usage: bash node-candidate.sh --check | --install | --rollback'; exit 2 ;;
esac
sha256sum --check --quiet SHA256SUMS
revision=$(cat revision.txt)
[[ $revision =~ ^[0-9a-f]{40}$ && $(uname -m) == "$(cat architecture.txt)" ]]
home=/opt/loom-node
file=$home/deploy/docker-compose.production.yml
manager=$home/bin/loom-node-manager
backup=$home/before-$revision
[[ $EUID == 0 && -f $file && -f $home/deploy/.env && -x $manager ]]
compose=(docker compose --env-file "$home/deploy/.env" -f "$file")
run_node() {
  "${compose[@]}" up -d --no-deps --pull never --wait --wait-timeout 130 loom-node
}
restore() {
  [[ -f $backup/compose && -x $backup/manager ]]
  install -m 644 "$backup/compose" "$file"
  install -m 755 "$backup/manager" "$manager"
  run_node
}
if [[ $1 == --rollback ]]; then restore; exit; fi
cd "$home"
"${compose[@]}" config --quiet
cid=$("${compose[@]}" ps -q loom-node)
[[ -n $cid && $(docker inspect -f '{{.State.Health.Status}}' "$cid") == healthy ]]
cd - >/dev/null
[[ ! -e $backup ]] || { echo 'Existing backup for this revision. Check the current installation.' >&2; exit 1; }
image=loom-node-candidate:$revision
work=$(mktemp -d "$home/deploy/.candidate.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
# Change just the runtime image. Keep the published MinIO and init pair together.
sed -E "/^  loom-node:$/,/^  [a-z-]+:$/ { s|^    image: ghcr.io/0800x/loom-node:.*|    image: $image|; s/^    pull_policy: always$/    pull_policy: never/; }" "$file" > "$work/compose"
grep -Fxq "    image: $image" "$work/compose"
"${compose[@]}" -f "$work/compose" config --quiet
echo 'Existing Node healthy. Archive and architecture checked.'
[[ $1 == --install ]] || exit 0
docker load -i node.tar.gz
[[ $(docker image inspect -f '{{index .Config.Labels "org.opencontainers.image.revision"}}' "$image") == "$revision" ]]
mkdir -m 700 "$backup"
cp "$file" "$backup/compose"
cp "$manager" "$backup/manager"
if install -m 644 "$work/compose" "$file" && run_node && install -m 755 loom-node-manager "$manager"; then
  echo "Node $revision ready. Keep the archive for rollback."
else
  echo 'Candidate failed, restoring previous configuration.' >&2
  restore
  exit 1
fi
