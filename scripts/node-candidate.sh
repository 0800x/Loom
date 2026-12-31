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
# Also serialize direct archive use outside the CLI updater.
exec 9>"$home/.candidate.lock"
flock -n 9 || { echo 'Another Loom candidate operation is running.' >&2; exit 1; }
compose=(docker compose --env-file "$home/deploy/.env" -f "$file")
for overlay in storage-legacy turn group-calls; do
  extra="$home/deploy/docker-compose.$overlay.yml"
  [[ ! -f $extra ]] || compose+=(-f "$extra")
done
doctor=$home/scripts/linux/diagnose-node.sh
# Do not turn maintenance downtime into an unexpected service start.
stopped=false
service_state() {
  local id
  id=$("${compose[@]}" ps --all -q loom-node) || return 1
  [[ $id =~ ^[0-9a-f]{12,64}$ ]] || return 1
  docker inspect -f '{{.State.Status}} {{.State.ExitCode}} {{.State.OOMKilled}} {{if .State.Health}}{{.State.Health.Status}}{{end}}' "$id"
}
run_node() {
  if [[ $stopped == true ]]; then
    "${compose[@]}" up --no-start --no-deps --pull never loom-node || return 1
    local state
    state=$(service_state) || return 1
    [[ $state == created\ * || $state == exited\ * ]]
    return
  fi
  "${compose[@]}" up -d --no-deps --pull never --wait --wait-timeout 130 loom-node
}
# Stage beside each destination so a short write cannot truncate a working file.
replace_file() {
  local mode=$1 source=$2 target=$3 tmp
  tmp=$(mktemp -- "${target}.new.XXXXXXXX") || return 1
  if install -m "$mode" -- "$source" "$tmp" && mv -fT -- "$tmp" "$target"; then
    return 0
  fi
  rm -f -- "$tmp"
  return 1
}
restore() {
  [[ -f $backup/compose && -x $backup/manager ]]
  replace_file 644 "$backup/compose" "$file"
  replace_file 755 "$backup/manager" "$manager"
  if [[ -f $backup/doctor ]]; then replace_file 755 "$backup/doctor" "$doctor"; fi
  if [[ -f $backup/cli ]]; then
    replace_file 755 "$backup/cli" /usr/local/bin/loom
    if [[ -f $backup/preview-version ]]; then
      replace_file 600 "$backup/preview-version" /etc/loom/preview-updates
      replace_file 755 "$backup/updater" "$home/bin/preview-update.py"
    else
      rm -f /etc/loom/preview-updates "$home/bin/preview-update.py"
    fi
  fi
  run_node
}
if [[ $1 == --rollback ]]; then
  state=$(service_state) || state=missing
  case "$state" in
    created\ *|exited\ *) stopped=true ;;
    missing) [[ ! -f $backup/stopped ]] || stopped=true ;;
  esac
  restore
  exit
fi
if [[ $1 == --enable-preview-updates ]]; then
  command -v python3 >/dev/null
  [[ -f /etc/loom/update-policy && $(cat /etc/loom/update-policy) == publisher ]] || { echo 'Manual approval policy retained. Preview tracking requires publisher policy.' >&2; exit 1; }
  cmp "$manager" loom-node-manager
  [[ -f /usr/local/bin/loom && ! -L /usr/local/bin/loom ]]
  [[ -f $backup/cli ]] || cp -p /usr/local/bin/loom "$backup/cli"
  replace_file 755 loom-cli.sh /usr/local/bin/loom
  replace_file 755 preview-update.py "$home/bin/preview-update.py"
  replace_file 600 version.txt /etc/loom/preview-updates
  echo 'Preview tracking enabled. Run loom update --check.'
  exit
fi
cd "$home"
"${compose[@]}" config --quiet
cid=$("${compose[@]}" ps --all -q loom-node)
[[ $cid =~ ^[0-9a-f]{12,64}$ ]] || { echo 'Expected one existing Node container. Run sudo loom doctor.' >&2; exit 1; }
state=$(service_state)
case "$state" in
  'running 0 false healthy') ;;
  'exited 0 false'*|'exited 143 false'*|'created 0 false'*) stopped=true ;;
  *) echo 'Node is unhealthy or did not stop cleanly. Run sudo loom doctor before updating.' >&2; exit 1 ;;
esac
cd - >/dev/null
if [[ -d $backup ]] && cmp -s "$manager" loom-node-manager && [[ $(docker inspect -f '{{.Config.Image}}' "$cid") == "loom-node-candidate:$revision" ]]; then
  if [[ $stopped == true ]]; then
    echo "Already installed and stopped: $revision"
  else
    echo "Already installed and healthy: $revision"
  fi
  exit 0
fi
[[ ! -e $backup ]] || { echo 'Existing backup for this revision. Check the current installation.' >&2; exit 1; }
image=loom-node-candidate:$revision
work=$(mktemp -d "$home/deploy/.candidate.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
cp "$file" "$work/original"
cp "$manager" "$work/manager"
# Change just the runtime image. Keep the published MinIO and init pair together.
sed -E "/^  loom-node:$/,/^  [a-z-]+:$/ { s@^    image: (ghcr.io/0800x/loom-node:.*|loom-node-candidate:[0-9a-f]{40})@    image: $image@; s/^    pull_policy: always$/    pull_policy: never/; }" "$work/original" > "$work/compose"
grep -Fxq "    image: $image" "$work/compose"
"${compose[@]}" -f "$work/compose" config --quiet
if [[ $stopped == true ]]; then
  echo 'Existing Node stopped. Update will leave it stopped.'
else
  echo 'Existing Node healthy.'
fi
echo 'Archive and architecture checked.'
[[ $1 == --install ]] || exit 0
docker load -i node.tar.gz
[[ $(docker image inspect -f '{{index .Config.Labels "org.opencontainers.image.revision"}}' "$image") == "$revision" ]]
# Loading an image may take minutes. A concurrent operator action invalidates preflight.
[[ $cid == "$("${compose[@]}" ps --all -q loom-node)" && $state == "$(service_state)" ]] || {
  echo 'Node state changed during preparation. Run the check again.' >&2
  exit 1
}
if ! cmp -s "$work/original" "$file" || ! cmp -s "$work/manager" "$manager"; then
  echo 'Installation changed during preparation. Run the check again.' >&2
  exit 1
fi
mkdir -m 700 "$backup"
if [[ $stopped == true ]]; then touch "$backup/stopped"; fi
cp "$work/original" "$backup/compose"
cp "$work/manager" "$backup/manager"
if [[ -f $doctor && ! -L $doctor ]]; then cp "$doctor" "$backup/doctor"; fi
if [[ -f /etc/loom/preview-updates ]]; then
  cp /usr/local/bin/loom "$backup/cli"
  cp /etc/loom/preview-updates "$backup/preview-version"
  cp "$home/bin/preview-update.py" "$backup/updater"
fi
refresh_cli() {
  if [[ -f $backup/doctor ]]; then replace_file 755 diagnose-node.sh "$doctor" || return 1; fi
  [[ -f $backup/preview-version ]] || return 0
  replace_file 755 loom-cli.sh /usr/local/bin/loom &&
  replace_file 755 preview-update.py "$home/bin/preview-update.py" &&
  replace_file 600 version.txt /etc/loom/preview-updates
}
if replace_file 644 "$work/compose" "$file" && run_node && replace_file 755 loom-node-manager "$manager" && refresh_cli; then
  if [[ $stopped == true ]]; then
    echo "Node $revision installed and stopped. Run loom start and sudo loom doctor to verify health. Keep the archive for rollback."
  else
    echo "Node $revision ready. Keep the archive for rollback."
  fi
else
  echo 'Candidate failed, restoring previous configuration.' >&2
  restore
  exit 1
fi
