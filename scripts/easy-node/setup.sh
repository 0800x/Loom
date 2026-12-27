#!/usr/bin/env bash
# No network, package manager or root access required.
set -euo pipefail
umask 077
cd -- "$(dirname -- "$0")"
case "${1:-}" in
  ""|--renew|--self-test) ;;
  *) echo "Use bash setup.sh [--renew]" >&2; exit 2 ;;
esac
if [[ $EUID == 0 && ${1:-} != --self-test ]]; then
  echo 'Run as the regular account that will own this Node.' >&2; exit 1
fi
chmod u+x ./node ./issue
exec ./node --experimental-strip-types ./easy.mjs "$@"
