#!/bin/sh
# N8-RA685 bauen: Firmware als .bin (ab 0x08002000) und .binX (Format der Retevis-Update-Datei).
#   tools/build.sh [Version]
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
OUT=build/out
mkdir -p "$OUT"
OBJCOPY=$(find "$(rustc --print sysroot)" -name llvm-objcopy -type f | head -1)
SIZE=$(find "$(rustc --print sysroot)" -name llvm-size -type f | head -1)
[ -n "$OBJCOPY" ] || { echo "llvm-objcopy fehlt: rustup component add llvm-tools"; exit 1; }
N8_VERSION="${1:-}" cargo build --release
ELF=target/thumbv7em-none-eabi/release/n8-ra685-fw
"$SIZE" "$ELF"
"$OBJCOPY" -O binary "$ELF" "$OUT/N8-RA685.bin"
python3 tools/pack_binx.py pack "$OUT/N8-RA685.bin" "$OUT/N8-RA685.binX"
ls -l "$OUT"
