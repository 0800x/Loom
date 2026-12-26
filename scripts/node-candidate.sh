#!/usr/bin/env bash
# Run only from a verified Actions archive on an existing production installation.
set -euo pipefail
umask 077
cd "$(dirname "$0")"
case "${1:-}" in
  --check|--install|--rollback|--enable-preview-updates) ;;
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
for overlay in storage-legacy turn group-calls; do
  extra="$home/deploy/docker-compose.$overlay.yml"
  [[ ! -f $extra ]] || compose+=(-f "$extra")
done
doctor=$home/scripts/linux/diagnose-node.sh
run_node() {
  "${compose[@]}" up -d --no-deps --pull never --wait --wait-timeout 130 loom-node
}
restore() {
  [[ -f $backup/compose && -x $backup/manager ]]
  install -m 644 "$backup/compose" "$file"
  install -m 755 "$backup/manager" "$manager"
  if [[ -f $backup/doctor ]]; then install -m 755 "$backup/doctor" "$doctor"; fi
  if [[ -f $backup/cli ]]; then
    install -m 755 "$backup/cli" /usr/local/bin/loom
    if [[ -f $backup/preview-version ]]; then
      install -m 600 "$backup/preview-version" /etc/loom/preview-updates
      install -m 755 "$backup/updater" "$home/bin/preview-update.py"
    else
      rm -f /etc/loom/preview-updates "$home/bin/preview-update.py"
    fi
  fi
  run_node
}
if [[ $1 == --rollback ]]; then restore; exit; fi
if [[ $1 == --enable-preview-updates ]]; then
  command -v python3 >/dev/null
  [[ -f /etc/loom/update-policy && $(cat /etc/loom/update-policy) == publisher ]] || { echo 'Manual approval policy retained. Preview tracking requires publisher policy.' >&2; exit 1; }
  cmp "$manager" loom-node-manager
  [[ -f /usr/local/bin/loom && ! -L /usr/local/bin/loom ]]
  [[ -f $backup/cli ]] || cp -p /usr/local/bin/loom "$backup/cli"
  install -m 755 loom-cli.sh /usr/local/bin/loom
  install -m 755 preview-update.py "$home/bin/preview-update.py"
  install -m 600 version.txt /etc/loom/preview-updates
  echo 'Preview tracking enabled. Run loom update --check.'
  exit
fi
cd "$home"
"${compose[@]}" config --quiet
cid=$("${compose[@]}" ps -q loom-node)
[[ -n $cid && $(docker inspect -f '{{.State.Health.Status}}' "$cid") == healthy ]] || { echo 'Current Node is not healthy. Run sudo loom doctor before updating.' >&2; exit 1; }
cd - >/dev/null
if [[ -d $backup ]] && cmp -s "$manager" loom-node-manager && [[ $(docker inspect -f '{{.Config.Image}}' "$cid") == "loom-node-candidate:$revision" ]]; then
  echo "Already installed and healthy: $revision"
  exit 0
fi
[[ ! -e $backup ]] || { echo 'Existing backup for this revision. Check the current installation.' >&2; exit 1; }
image=loom-node-candidate:$revision
work=$(mktemp -d "$home/deploy/.candidate.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
# Change just the runtime image. Keep the published MinIO and init pair together.
sed -E "/^  loom-node:$/,/^  [a-z-]+:$/ { s@^    image: (ghcr.io/0800x/loom-node:.*|loom-node-candidate:[0-9a-f]{40})@    image: $image@; s/^    pull_policy: always$/    pull_policy: never/; }" "$file" > "$work/compose"
grep -Fxq "    image: $image" "$work/compose"
"${compose[@]}" -f "$work/compose" config --quiet
echo 'Existing Node healthy. Archive and architecture checked.'
[[ $1 == --install ]] || exit 0
docker load -i node.tar.gz
[[ $(docker image inspect -f '{{index .Config.Labels "org.opencontainers.image.revision"}}' "$image") == "$revision" ]]
mkdir -m 700 "$backup"
cp "$file" "$backup/compose"
cp "$manager" "$backup/manager"
if [[ -f $doctor && ! -L $doctor ]]; then cp "$doctor" "$backup/doctor"; fi
if [[ -f /etc/loom/preview-updates ]]; then
  cp /usr/local/bin/loom "$backup/cli"
  cp /etc/loom/preview-updates "$backup/preview-version"
  cp "$home/bin/preview-update.py" "$backup/updater"
fi
refresh_cli() {
  if [[ -f $backup/doctor ]]; then install -m 755 diagnose-node.sh "$doctor" || return 1; fi
  [[ -f $backup/preview-version ]] || return 0
  install -m 755 loom-cli.sh /usr/local/bin/loom &&
  install -m 755 preview-update.py "$home/bin/preview-update.py" &&
  install -m 600 version.txt /etc/loom/preview-updates
}
if install -m 644 "$work/compose" "$file" && run_node && install -m 755 loom-node-manager "$manager" && refresh_cli; then
  echo "Node $revision ready. Keep the archive for rollback."
else
  echo 'Candidate failed, restoring previous configuration.' >&2
  restore
  exit 1
fi
