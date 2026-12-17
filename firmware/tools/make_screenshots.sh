#!/bin/sh
# Bildschirmfotos der Firmware aus dem Simulator nach docs/screenshots/
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
HOST=$(rustc -vV | sed -n 's/^host: //p')
cd "$ROOT/sim"
cargo run --release --target "$HOST" -- "$ROOT/docs/screenshots"
