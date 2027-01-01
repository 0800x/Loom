#!/usr/bin/env bash
# Run from the repository root after flutter pub get in apps/loom.
set -euo pipefail
config=${1:-apps/loom/.dart_tool/package_config.json}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# Use the plugin's own reviewed hash and build flags. Revisit these on upgrades.
grep -A 8 '^  sqlcipher_flutter_libs:' apps/loom/pubspec.lock | grep -Fq 'dd1fcc74d5baf3c36ad53e2652b2d06c9f8747494a3ccde0076e88b159dfe622'
curl --retry 3 --max-time 120 -fsSL --proto '=https' https://pub.dev/api/archives/sqlcipher_flutter_libs-0.6.8.tar.gz -o "$tmp/plugin.tgz"
echo "dd1fcc74d5baf3c36ad53e2652b2d06c9f8747494a3ccde0076e88b159dfe622  $tmp/plugin.tgz" | sha256sum -c -
tar -xOf "$tmp/plugin.tgz" linux/CMakeLists.txt > "$tmp/plugin.cmake"
read -r url hash < <(sed -nE 's/^file\(DOWNLOAD "(https:[^"]+)" .*EXPECTED_HASH SHA512=([a-f0-9]{128})\)$/\1 \2/p' "$tmp/plugin.cmake")
curl --retry 3 --max-time 120 -fsSL --proto '=https' "$url" -o "$tmp/sqlcipher.c"
echo "$hash  $tmp/sqlcipher.c" | sha512sum -c -
mapfile -t defs < <(sed -nE 's/^  ((SQLITE_|HAVE_)[A-Za-z0-9_=]+)$/-D\1/p' "$tmp/plugin.cmake")
gcc -fPIC -shared "${defs[@]}" "$tmp/sqlcipher.c" -o "$tmp/cipher.so" -lcrypto -ldl -lpthread -lm
dart --packages="$config" packages/loom_storage/tool/check_cipher_migration.dart "$tmp/cipher.so"
