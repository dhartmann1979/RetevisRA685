#!/usr/bin/env python3
"""Firmware-Abbild (.bin ab 0x08002000) in das Format der Retevis-Update-Datei (.binX)
umwandeln und zurück: jedes Byte XOR 0x03 (so ist die Werks-Datei RA685_20210703.binX aufgebaut).

  tools/pack_binx.py pack   N8-RA685.bin  N8-RA685.binX
  tools/pack_binx.py unpack Werk.binX     Werk.bin
"""
import struct
import sys

KEY = 0x03
APP_BASE = 0x08002000
APP_MAX = 56 * 1024


def xor(data: bytes) -> bytes:
    return bytes(b ^ KEY for b in data)


def check_app(img: bytes) -> None:
    if len(img) > APP_MAX:
        sys.exit(f"Abbild zu groß: {len(img)} Byte, höchstens {APP_MAX}")
    sp, reset = struct.unpack_from("<II", img, 0)
    if sp & 0xFFFF0000 != 0x20000000 or not APP_BASE <= reset & ~1 < APP_BASE + APP_MAX:
        sys.exit(f"Kein App-Abbild für 0x{APP_BASE:08X}: SP=0x{sp:08X} Reset=0x{reset:08X}")


def main() -> None:
    if len(sys.argv) != 4 or sys.argv[1] not in ("pack", "unpack"):
        sys.exit(__doc__)
    src = open(sys.argv[2], "rb").read()
    out = xor(src)
    check_app(src if sys.argv[1] == "pack" else out)
    open(sys.argv[3], "wb").write(out)
    print(f"{sys.argv[3]}: {len(out)} Byte")


if __name__ == "__main__":
    main()
