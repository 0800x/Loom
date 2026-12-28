#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
rustup target add wasm32-unknown-unknown
if [[ "$(wasm-bindgen --version 2>/dev/null || true)" != "wasm-bindgen 0.2.130" ]]; then
  cargo install wasm-bindgen-cli --version '=0.2.130' --locked
fi
cd native/loom_mls
cargo build --locked --release --target wasm32-unknown-unknown
wasm-bindgen --target web --out-dir ../../services/loom_server/web/public/mls target/wasm32-unknown-unknown/release/loom_mls.wasm
