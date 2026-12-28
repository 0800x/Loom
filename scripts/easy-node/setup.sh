#!/usr/bin/env bash
# No network, package manager or root access required.
set -euo pipefail
umask 077
cd -- "$(dirname -- "$0")"
case "${1:-}" in
  ""|--renew|--self-test|--web-on|--web-off) ;;
  *) echo "Use bash setup.sh [--web-on|--web-off|--renew|--self-test]" >&2; exit 2 ;;
esac
if [[ $EUID == 0 && ${1:-} != --self-test ]]; then
  echo 'Run as the regular account that will own this Node.' >&2; exit 1
fi
for required in node issue easy.mjs web/dist/index.html package.json; do
  [[ -s "$required" ]] || { echo "Missing $required. Extract the complete offline ZIP." >&2; exit 1; }
done
chmod u+x ./node ./issue
exec ./node --experimental-strip-types ./easy.mjs "$@"
