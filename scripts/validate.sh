#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

require() {
  command -v "$1" >/dev/null || {
    echo "ERROR: $1 is not installed or not on PATH" >&2
    exit 127
  }
}

for tool in python3 node npm flutter dart cargo go docker; do require "$tool"; done

python3 scripts/repository_audit.py
python3 scripts/validate-security-config.py
node scripts/chaos_node.mjs
python3 scripts/test-node-setup.py
python3 scripts/test-preview-update.py
python3 scripts/test-node-production.py

printf '\n==> Validating Node server\n'
(
  cd "$ROOT/services/loom_server"
  npm ci --ignore-scripts --no-audit --no-fund
  issuer_dir="$(mktemp -d)"
  trap 'rm -rf "$issuer_dir"' EXIT
  go build -o "$issuer_dir/issue" "$ROOT/scripts/easy-node/certificate.go"
  LOOM_TEST_EASY_ISSUER="$issuer_dir/issue" npm test
)

printf '\n==> Validating native cryptography\n'
cargo test --locked --manifest-path native/loom_mls/Cargo.toml
cargo build --locked --manifest-path native/loom_mls/Cargo.toml
cargo fmt --check --manifest-path native/loom_vodozemac_poc/Cargo.toml
cargo clippy --locked --manifest-path native/loom_vodozemac_poc/Cargo.toml --all-targets -- -D warnings
cargo test --locked --manifest-path native/loom_vodozemac_poc/Cargo.toml
cargo build --locked --release --manifest-path native/loom_vodozemac_poc/Cargo.toml
export LOOM_VODOZEMAC_POC_LIB="$ROOT/native/loom_vodozemac_poc/target/release/libloom_vodozemac_poc.so"

printf '\n==> Validating Dart packages\n'
for dir in \
  packages/loom_models \
  packages/loom_identity \
  packages/loom_protocol \
  packages/loom_federation \
  packages/loom_storage \
  packages/loom_sessions \
  packages/loom_session_vodozemac_poc \
  packages/loom_dtn \
  packages/loom_messaging \
  packages/loom_transport; do
  echo "==> $dir"
  (
    cd "$ROOT/$dir"
    dart pub get
    dart format --output=none --set-exit-if-changed .
    dart analyze --fatal-infos
    dart test
  )
done

printf '\n==> Validating Flutter projects\n'
for dir in \
  packages/loom_crypto_bridge \
  packages/loom_design \
  packages/loom_calls \
  apps/loom \
  apps/loom_node_ui; do
  echo "==> $dir"
  (
    cd "$ROOT/$dir"
    flutter pub get
    dart format --output=none --set-exit-if-changed .
    flutter analyze --fatal-infos
    flutter test
  )
done

printf '\n==> Validating native MLS integrations\n'
(
  cd "$ROOT/packages/loom_transport"
  LOOM_TEST_MLS_LIBRARY="$ROOT/native/loom_mls/target/debug/libloom_mls.so" \
    dart test test/group_session_integration_test.dart
)
(
  cd "$ROOT/apps/loom"
  LOOM_TEST_MLS_LIBRARY="$ROOT/native/loom_mls/target/debug/libloom_mls.so" \
    flutter test test/groups_controller_native_test.dart test/message_notifications_test.dart
)

printf '\n==> Validating Node Manager\n'
(
  cd "$ROOT/tools/loom_node_manager"
  go test ./...
  go vet ./...
)

printf '\nAll repository validation steps passed.\n'
