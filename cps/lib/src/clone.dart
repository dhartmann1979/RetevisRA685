// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Die N8schicht
//
// Das Programmierprotokoll der RA685-Firmware (Codeplug lesen und schreiben, Sprung in den Update-Modus).
// Beobachtet am Gerät (Firmware 01.005, 9600 8N1) und im Kommando-Parser der Originalfirmware:
//   'E'                      Ende / Reset der Sitzung; vor dem Start einmal senden und die Antwort verwerfen
//   "PROGROMWLTU"            Programmiermodus; die Antwort endet mit 0x06
//   'F'                      Kennung: genau 8 Byte (01 36 01 74 04 00 05 20 bei 01.005)
//   'R' addr16(BE) 0x40      Lesen: Antwort 4 Byte Kopf (cmd, addr16 BE, len) + 64 Datenbytes, kein ACK
//   'W' addr16(BE) 0x20 +32  Schreiben: Antwort 1 Byte 0x06
//   'U' "UPDATE"             Firmware setzt EEPROM[0x1EA0] = 0x55 und springt in den Bootloader
// Das EEPROM hat 8 KiB; dahinter wiederholt es sich. Geschrieben wird nur 0x0000-0x1C1F wie von der Werks-CPS:
// ab 0x1D00 liegen Kalibrierung, Update-Flag und Kennung, die die CPS nie anfasst.
import 'dart:typed_data';

import 'link.dart';

class CloneError implements Exception {
  final String message;
  CloneError(this.message);
  @override
  String toString() => message;
}

class Ra685Clone {
  static const baud = 9600;
  static const magic = 'PROGROMWLTU';
  static const ack = 0x06;
  static const eepromSize = 0x2000;
  static const readEnd = 0x1C40; // so weit liest die Werks-CPS
  static const writeEnd = 0x1C20; // nie darüber hinaus schreiben
  static const readBlock = 0x40;
  static const writeBlock = 0x20;
  static const calStart = 0x1D00;
  static const updateFlag = 0x1EA0;
  static const identAddr = 0x1FD0;

  final ByteLink link;
  Ra685Clone(this.link);

  /// Sitzung beginnen: liefert die 8 Byte Kennung
  Future<Uint8List> start() async {
    link.clear();
    await link.write('E'.codeUnits);
    await link.drainFor(quietMs: 150, timeoutMs: 600);
    await link.write(magic.codeUnits);
    final resp = await link.drainFor(quietMs: 120, timeoutMs: 1500);
    if (resp.isEmpty || resp.last != ack) {
      throw CloneError(resp.isEmpty
          ? 'Das Funkgerät antwortet nicht. Ist es eingeschaltet und das Kabel richtig eingesteckt?'
          : 'Unerwartete Antwort auf den Programmiermodus: ${hex(resp)}');
    }
    await link.write('F'.codeUnits);
    final id = await link.read(8);
    if (id == null) throw CloneError('Das Funkgerät hat keine Kennung gesendet.');
    return id;
  }

  Future<void> end() async {
    try {
      await link.write('E'.codeUnits);
    } catch (_) {}
  }

  Future<Uint8List> readBlockAt(int addr) async {
    await link.write([0x52, addr >> 8, addr & 0xFF, readBlock]);
    final r = await link.read(4 + readBlock, timeoutMs: 2000);
    if (r == null) throw CloneError('Keine Antwort beim Lesen von 0x${addr.toRadixString(16).padLeft(4, '0')}.');
    final a = (r[1] << 8) | r[2];
    if (a != addr || r[3] != readBlock) {
      throw CloneError('Falscher Block: erwartet 0x${addr.toRadixString(16)}, bekommen ${hex(r.sublist(0, 4))}');
    }
    return Uint8List.fromList(r.sublist(4));
  }

  Future<void> writeBlockAt(int addr, List<int> data) async {
    if (data.length != writeBlock) throw ArgumentError('Ein Schreibblock hat 32 Byte');
    if (addr < 0 || addr + writeBlock > writeEnd) {
      throw CloneError('Schreiben bei 0x${addr.toRadixString(16)} ist gesperrt (Kalibrierung, Update-Flag).');
    }
    await link.write([0x57, addr >> 8, addr & 0xFF, writeBlock, ...data]);
    final r = await link.read(1, timeoutMs: 2000);
    if (r == null || r[0] != ack) {
      throw CloneError('Kein ACK beim Schreiben von 0x${addr.toRadixString(16).padLeft(4, '0')}.');
    }
  }

  /// Liest das ganze EEPROM (8 KiB, mit Kalibrierung) oder nur den Codeplug-Bereich
  Future<Uint8List> readAll({bool full = true, void Function(double)? progress}) async {
    final end = full ? eepromSize : readEnd;
    final out = Uint8List(end);
    for (var a = 0; a < end; a += readBlock) {
      out.setRange(a, a + readBlock, await readBlockAt(a));
      progress?.call((a + readBlock) / end);
    }
    return out;
  }

  /// Schreibt den Codeplug-Bereich 0x0000-0x1C1F. Blöcke, die gleich bleiben, werden übersprungen, wenn `before`
  /// (der zuvor gelesene Stand) angegeben ist.
  Future<int> writeCodeplug(Uint8List image, {Uint8List? before, void Function(double)? progress}) async {
    if (image.length < writeEnd) throw ArgumentError('Codeplug zu kurz');
    var n = 0;
    for (var a = 0; a < writeEnd; a += writeBlock) {
      final blk = image.sublist(a, a + writeBlock);
      final same = before != null && before.length >= a + writeBlock && _eq(before.sublist(a, a + writeBlock), blk);
      if (!same) {
        await writeBlockAt(a, blk);
        n++;
      }
      progress?.call((a + writeBlock) / writeEnd);
    }
    return n;
  }

  /// Schickt das Gerät in den Update-Modus (Bootloader). Danach spricht nur noch der Bootloader.
  Future<void> enterUpdate() async {
    await link.write([0x55, ...'UPDATE'.codeUnits]);
  }

  static bool _eq(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
