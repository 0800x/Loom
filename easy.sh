#!/usr/bin/env bash
# Loom LAN setup or one-time upgrade of a healthy Docker Node.
set -euo pipefail
umask 077
version=0.7.5
tag=preview-0.7.5-a685a718e15e
base="https://github.com/0800x/Loom/releases/download/$tag"
case "$(uname -sm)" in
  'Linux x86_64') arch=amd64; pin=9b5ef2436093ab8900b947bd7a197f65a8ab3ab7838a0a7552e0f6ca533a24a5 ;;
  'Linux aarch64') arch=arm64; pin=724e6a7a7aa4be7c4aee1280bf303d323a5e8c85220bd32271db6da95afc69f2 ;;
  *) echo 'Requires Linux x86_64 or aarch64.' >&2; exit 1 ;;
esac
download() {
  curl --proto '=https' --proto-redir '=https' -fLsS --retry 2 "$base/$1" -o "$2"
}
case "${1:-easy}" in
  upgrade|upgrade-track)
    [[ $EUID == 0 && -f /opt/loom-node/deploy/.env ]] || { echo 'Requires sudo and an existing Docker Node in /opt/loom-node.' >&2; exit 1; }
    exec 9>/run/lock/loom-node-update.lock
    flock -n 9 || { echo 'Another update is running.' >&2; exit 1; }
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
    work=$(mktemp -d /root/loom-0.7.5.XXXXXXXX)
    echo "Keep for rollback: $work"
    cd "$work"
    download "Loom-Node-0.10.21-Manager-0.8.18-linux-$arch.zip" upgrade.zip
    echo "$pin  upgrade.zip" | sha256sum -c -
    if command -v unzip >/dev/null; then unzip -q upgrade.zip; else python3 -I -m zipfile -e upgrade.zip .; fi
    [[ $(cat version.txt) == "$version" && $(cat revision.txt) == "a685a718e15e286ab3e5061e564efb7bafbe3a8e" ]] || { echo 'Unexpected build identity.' >&2; exit 1; }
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
    [[ $hash =~ ^[0-9a-f]{64}$ ]]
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
