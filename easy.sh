#!/usr/bin/env bash
# Loom LAN setup or one-time upgrade of a healthy Docker Node.
set -euo pipefail
umask 077
version=0.8.5
tag=v0.8.5
base="https://github.com/0800x/Loom/releases/download/$tag"
case "$(uname -sm)" in
  'Linux x86_64') arch=amd64; pin=4cd7a651a05cad6663595bf37e30c98e593f9a14c167170610ae0e799a7743a4; easy_pin=e7994322a876c677ae1de9be9c85629b95be054fbb79567cfe43964da77dab9a ;;
  'Linux aarch64') arch=arm64; pin=e11b828b0939a17d899ad61b87ab64c204ac6467f6a34c6656370fc239f21221; easy_pin=97384ded8b16e30c2c1792e05c7d62eec754bf5e74b7133cb322d7b2c7b08cf3 ;;
  *) echo 'Requires Linux x86_64 or aarch64.' >&2; exit 1 ;;
esac
download() {
  echo "Downloading $1" >&2
  curl --connect-timeout 20 --speed-limit 1024 --speed-time 90 --max-time 1800 --progress-bar --proto '=https' --proto-redir '=https' -fLS --retry 2 "$base/$1" -o "$2"
}
case "${1:-easy}" in
  upgrade|upgrade-track)
    [[ $EUID == 0 && -f /opt/loom-node/deploy/.env ]] || { echo 'Requires sudo and an existing Docker Node in /opt/loom-node.' >&2; exit 1; }
    exec 9>/run/lock/loom-node-update.lock
    flock -n 9 || { echo 'Another update holds the lock. Check sudo lslocks | grep loom. Leave Node running and wait for the updater to exit.' >&2; exit 1; }
    for cmd in docker curl flock sha256sum; do
      command -v "$cmd" >/dev/null || { echo "Missing command: $cmd" >&2; exit 1; }
    done
    if ! command -v unzip >/dev/null && ! command -v python3 >/dev/null; then
      echo 'Install unzip or Python 3 to extract the verified archive.' >&2; exit 1
    fi
    if [[ -f /etc/loom/preview-updates ]]; then
      installed=$(cat /etc/loom/preview-updates)
      [[ $installed =~ ^[0-9]+[.][0-9]+[.][0-9]+$ ]] || { echo 'Invalid preview version.' >&2; exit 1; }
      if [[ $(printf '%s\n' "$installed" "$version" | sort -V | tail -1) != "$version" ]]; then
        echo "A newer preview ($installed) is installed. No changes made."; exit 0
      fi
    fi
    if [[ $1 == upgrade-track ]]; then
      [[ -f /etc/loom/update-policy && $(cat /etc/loom/update-policy) == publisher && -f /usr/local/bin/loom && ! -L /usr/local/bin/loom ]] || { echo 'Publisher policy and the standard Loom CLI are required. Use upgrade for a one-time installation.' >&2; exit 1; }
      command -v python3 >/dev/null
    fi
    deploy=/opt/loom-node/deploy
    compose=(docker compose --env-file "$deploy/.env" -f "$deploy/docker-compose.production.yml")
    for overlay in storage-legacy turn group-calls; do
      extra="$deploy/docker-compose.$overlay.yml"
      [[ ! -f $extra ]] || compose+=(-f "$extra")
    done
    echo 'Checking current Node health...'
    cid=$("${compose[@]}" ps -q loom-node)
    if [[ -z $cid || $(docker inspect -f '{{.State.Health.Status}}' "$cid") != healthy ]]; then
      echo 'Node must be healthy before upgrading. If stopped, run loom start. Check sudo loom doctor and retry when healthy.' >&2
      exit 1
    fi
    work=$(mktemp -d /root/loom-0.8.5.XXXXXXXX)
    echo "Keep for rollback: $work"
    cd "$work"
    download "Loom-Node-0.10.27-Manager-0.8.21-linux-$arch.zip" upgrade.zip
    echo "$pin  upgrade.zip" | sha256sum -c -
    if command -v unzip >/dev/null; then unzip -q upgrade.zip; else python3 -I -m zipfile -e upgrade.zip .; fi
    [[ $(cat version.txt) == "$version" && $(cat revision.txt) == "604e225e4fa48f20cb3b41bfffaf8dd7d94080a4" ]] || { echo 'Unexpected build identity.' >&2; exit 1; }
    echo 'Archive verified. Installing Node and waiting for health checks...'
    bash node-candidate.sh --install
    if [[ $1 == upgrade-track && ! -f /etc/loom/preview-updates ]]; then bash node-candidate.sh --enable-preview-updates; fi
    ;;
  easy)
    [[ $EUID != 0 && ! -e /opt/loom-node ]] || { echo 'For existing Docker installations see release/node-upgrade.md. Already tracking previews? Use sudo loom update --check. Fresh LAN installations require a non-root account.' >&2; exit 1; }
    prefix="$HOME/.local/opt/loom-node"
    target="$HOME/.local/bin/loom-easy"
    mkdir -p "$prefix" "$HOME/.local/bin"
    if [[ -e $target && ! -L $target ]]; then echo "Refusing to overwrite $target" >&2; exit 1; fi
    work=$(mktemp -d "$prefix/.install.XXXXXXXX")
    trap 'rm -rf -- "$work"' EXIT
    name="Loom-$version-node-linux-$arch-easy.tar.gz"
    download SHA256SUMS "$work/sums"
    download "$name" "$work/$name"
    hash=$(awk -v file="$name" '$2==file {print $1}' "$work/sums")
    [[ $hash == "$easy_pin" ]] || { echo "Unexpected Easy Node digest." >&2; exit 1; }
    (cd "$work"; echo "$hash  $name" | sha256sum -c -)
    mkdir "$work/app"
    tar -xzf "$work/$name" --no-same-owner -C "$work/app"
    cat > "$work/app/start" <<'LAUNCH'
#!/bin/sh
set -eu
here=$(dirname "$(readlink -f "$0")")
cd "$here"
exec "$here/node" --experimental-strip-types "$here/easy.mjs" "$@"
LAUNCH
    chmod 700 "$work/app/start"
    "$work/app/start" --self-test >/dev/null
    dest="$prefix/$tag"
    if [[ ! -e $dest ]]; then mv -T "$work/app" "$dest"; fi
    ln -s "$dest/start" "$work/current"
    mv -Tf "$work/current" "$target"
    echo "Start your server with $target"
    ;;
  *) echo 'Usage: bash easy.sh [easy|upgrade|upgrade-track]' >&2; exit 2 ;;
esac
