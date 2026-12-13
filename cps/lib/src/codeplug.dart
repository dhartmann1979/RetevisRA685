// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Die N8schicht
//
// Der Codeplug der RA685-Originalfirmware (01.005), abgeleitet aus Daniels Gerät (8-KiB-EEPROM-Dump):
//   0x0000  128 Kanäle à 16 Byte: RX (4 Byte BCD, LE, 10 Hz), TX (dito, FF.. = kein Senden),
//           RX-Ton, TX-Ton (je 2 Byte LE; 0 = aus, CTCSS in 0,1 Hz, DCS mit Bit 15), Byte 12-14, Byte 15 Flags
//   0x0C00  128 Namen à 16 Byte (10 Zeichen, mit Leerzeichen aufgefüllt)
//   0x1A00  Grundeinstellungen (noch nicht entschlüsselt, bleiben unverändert)
//   0x1D00  Kalibrierung, 0x1EA0 Update-Flag, 0x1FD0 Kennung: nie schreiben
// Leere Kanäle sind ganz 0xFF. Was nicht entschlüsselt ist, bleibt Byte für Byte erhalten: die CPS ändert nur die
// Felder, die sie kennt.
import 'dart:typed_data';

import 'clone.dart';

class Tone {
  /// 0 = aus; CTCSS: Zehntel-Hz; DCS: Bit 15 gesetzt, Rest roh (Kodierung noch nicht bestätigt)
  final int raw;
  const Tone(this.raw);
  static const off = Tone(0);
  bool get isOff => raw == 0 || raw == 0xFFFF;
  bool get isDcs => !isOff && (raw & 0x8000) != 0;
  static Tone ctcss(double hz) => Tone((hz * 10).round());
  @override
  String toString() {
    if (isOff) return '–';
    if (isDcs) return 'DCS 0x${(raw & 0x7FFF).toRadixString(16)}';
    return '${(raw / 10).toStringAsFixed(1).replaceAll('.', ',')} Hz';
  }
}

class Channel {
  int number; // 1..128
  String name;
  int rxHz;
  int? txHz; // null = nur Empfang
  Tone rxTone, txTone;
  /// Byte 12-15 roh; Bedeutung der Flags noch offen (0x40 bei PMR/Freenet, 0x44 bei Relais beobachtet)
  Uint8List extra;

  Channel({
    required this.number,
    required this.name,
    required this.rxHz,
    this.txHz,
    this.rxTone = Tone.off,
    this.txTone = Tone.off,
    Uint8List? extra,
  }) : extra = extra ?? Uint8List.fromList([0, 0, 1, 0x40]);

  int get flags => extra[3];
  bool get rxOnly => txHz == null;

  String get txLabel {
    if (txHz == null) return 'nur RX';
    final d = txHz! - rxHz;
    if (d == 0) return 'simplex';
    final mhz = (d / 1e6).toStringAsFixed(3).replaceAll('.', ',');
    return d > 0 ? '+$mhz MHz' : '$mhz MHz';
  }

  static String mhz(int hz, {int digits = 5}) => (hz / 1e6).toStringAsFixed(digits).replaceAll('.', ',');
}

/// BCD, little endian, Einheit 10 Hz: 00 25 90 14 = 14902500 = 149,025 MHz
int? bcdToHz(List<int> b) {
  if (b.every((x) => x == 0xFF)) return null;
  var v = 0;
  for (var i = 3; i >= 0; i--) {
    final hi = b[i] >> 4, lo = b[i] & 0xF;
    if (hi > 9 || lo > 9) return null;
    v = v * 100 + hi * 10 + lo;
  }
  return v * 10;
}

List<int> hzToBcd(int? hz) {
  if (hz == null) return [0xFF, 0xFF, 0xFF, 0xFF];
  var v = hz ~/ 10;
  final out = List<int>.filled(4, 0);
  for (var i = 0; i < 4; i++) {
    final two = v % 100;
    out[i] = ((two ~/ 10) << 4) | (two % 10);
    v ~/= 100;
  }
  return out;
}

class Codeplug {
  static const channels = 128;
  static const chanBase = 0x0000, chanSize = 16;
  static const nameBase = 0x0C00, nameSize = 16, nameLen = 10;

  /// Das ganze Abbild (mindestens bis 0x1C40); unbekannte Bereiche bleiben, wie sie gelesen wurden
  final Uint8List image;
  Codeplug(this.image) {
    if (image.length < Ra685Clone.readEnd) throw ArgumentError('Abbild zu kurz: ${image.length} Byte');
  }

  factory Codeplug.empty() => Codeplug(Uint8List(Ra685Clone.eepromSize)..fillRange(0, Ra685Clone.eepromSize, 0xFF));

  Channel? channel(int n) {
    final o = chanBase + (n - 1) * chanSize;
    final rec = image.sublist(o, o + chanSize);
    final rx = bcdToHz(rec.sublist(0, 4));
    if (rx == null) return null;
    final no = nameBase + (n - 1) * nameSize;
    final name = String.fromCharCodes(image.sublist(no, no + nameLen).where((c) => c != 0xFF && c != 0)).trimRight();
    return Channel(
      number: n,
      name: name,
      rxHz: rx,
      txHz: bcdToHz(rec.sublist(4, 8)),
      rxTone: Tone(rec[8] | (rec[9] << 8)),
      txTone: Tone(rec[10] | (rec[11] << 8)),
      extra: Uint8List.fromList(rec.sublist(12, 16)),
    );
  }

  List<Channel> get all => [for (var n = 1; n <= channels; n++) channel(n)].whereType<Channel>().toList();

  void setChannel(Channel c) {
    final o = chanBase + (c.number - 1) * chanSize;
    final rec = <int>[
      ...hzToBcd(c.rxHz),
      ...hzToBcd(c.txHz),
      c.rxTone.raw & 0xFF, c.rxTone.raw >> 8,
      c.txTone.raw & 0xFF, c.txTone.raw >> 8,
      ...c.extra,
    ];
    image.setRange(o, o + chanSize, rec);
    final no = nameBase + (c.number - 1) * nameSize;
    final name = c.name.length > nameLen ? c.name.substring(0, nameLen) : c.name;
    final bytes = name.codeUnits.map((u) => u < 0x20 || u > 0x7E ? 0x3F : u).toList();
    image.setRange(no, no + nameLen, [...bytes, ...List.filled(nameLen - bytes.length, 0x20)]);
  }

  void clearChannel(int n) {
    final o = chanBase + (n - 1) * chanSize;
    image.fillRange(o, o + chanSize, 0xFF);
    final no = nameBase + (n - 1) * nameSize;
    image.fillRange(no, no + nameSize, 0xFF);
  }

  /// Kennung im EEPROM (0x1FD0), wie sie auch in der Firmware steht
  Uint8List? get identBlock =>
      image.length >= Ra685Clone.identAddr + 16 ? image.sublist(Ra685Clone.identAddr, Ra685Clone.identAddr + 16) : null;

  /// Hat das Abbild Kalibrierdaten (ganzes 8-KiB-Backup)?
  bool get hasCalibration => image.length >= Ra685Clone.eepromSize && image[Ra685Clone.calStart] != 0xFF;
}
