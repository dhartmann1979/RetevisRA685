// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Die N8schicht
//
// Firmware-Dateien fürs RA685. Retevis liefert .binX: das App-Abbild, jedes Byte mit 0x03 XOR-verknüpft. Dekodiert
// beginnt es mit der Cortex-M-Vektortabelle (GD32F3x0) und gehört nach 0x08002000; davor liegen 8 KiB Bootloader, die der
// Flasher nie schreibt. Eine N8-Firmware kommt als .bin (Klartext) und wird beim Flashen genauso geprüft.
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

class FirmwareImage {
  static const xorKey = 0x03;
  static const loadAddress = 0x08002000;
  static const flashEnd = 0x08010000; // 64 KiB
  static const maxSize = flashEnd - loadAddress; // 56 KiB
  static const ramStart = 0x20000000, ramEnd = 0x20004000; // GD32F330: 8 KiB RAM; etwas Luft nach oben für Varianten

  final String name;
  /// Klartext (dekodiert)
  final Uint8List plain;
  final bool wasBinX;
  FirmwareImage._(this.name, this.plain, this.wasBinX);

  static Uint8List xor(List<int> data) => Uint8List.fromList([for (final b in data) b ^ xorKey]);

  /// Liest eine Datei: .binX wird dekodiert; bei anderen Endungen entscheidet die Vektortabelle
  factory FirmwareImage.fromFile(String name, List<int> bytes) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.binx')) return FirmwareImage._(name, xor(bytes), true);
    final raw = Uint8List.fromList(bytes);
    if (checkVectors(raw) == null) return FirmwareImage._(name, raw, false);
    final dec = xor(bytes);
    if (checkVectors(dec) == null) return FirmwareImage._(name, dec, true);
    return FirmwareImage._(name, raw, false);
  }

  int get size => plain.length;
  int get initialSp => _u32(plain, 0);
  int get resetVector => _u32(plain, 4);
  String get sha256hex => sha256.convert(wasBinX ? xor(plain) : plain).toString();

  /// Für den Bootloader: so, wie die Originaldatei kodiert war (ob der Bootloader binX oder Klartext erwartet, ist
  /// noch offen; siehe flasher.dart)
  Uint8List get binX => xor(plain);

  /// null, wenn das Abbild passt; sonst der Grund auf Deutsch
  String? get problem => checkVectors(plain);

  static String? checkVectors(Uint8List b) {
    if (b.length < 64) return 'Datei zu kurz für eine Firmware.';
    if (b.length > maxSize) return 'Datei zu groß: ${b.length} Byte, Platz sind $maxSize Byte ab 0x08002000.';
    final sp = _u32(b, 0), rv = _u32(b, 4);
    if (sp < ramStart || sp > ramEnd || (sp & 3) != 0) {
      return 'Kein gültiger Stapelzeiger (0x${sp.toRadixString(16)}). Ist das eine Firmware fürs RA685?';
    }
    if ((rv & 1) == 0 || rv < loadAddress || rv >= loadAddress + b.length) {
      return 'Der Startpunkt 0x${rv.toRadixString(16)} liegt nicht im Abbild ab 0x08002000.';
    }
    return null;
  }

  /// Steht die RA685-Kennung (01 36 01 74, wie im EEPROM bei 0x1FD0) im Abbild? Dann ist es eine Originalfirmware.
  bool get hasStockIdent {
    for (var i = 0; i + 4 <= plain.length; i++) {
      if (plain[i] == 0x01 && plain[i + 1] == 0x36 && plain[i + 2] == 0x01 && plain[i + 3] == 0x74) return true;
    }
    return false;
  }

  static int _u32(List<int> b, int o) => b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24);
}
