// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Die N8schicht
//
// Der Ablauf beim Flashen. Was bekannt ist:
//   1. Backup: das ganze EEPROM (8 KiB, mit Kalibrierung) über das Programmierprotokoll lesen und speichern.
//   2. Update-Modus: 'U' "UPDATE" an die laufende Firmware; sie setzt EEPROM[0x1EA0] = 0x55 und startet den
//      Bootloader bei 0x08000000.
//   3. Schreiben: das Protokoll des Bootloaders ist NOCH NICHT BEKANNT (die Retevis-CPS enthält keinen Updater, der
//      Bootloader ist übers Kabel nicht lesbar). Bis es am Gerät bestätigt ist, bleibt Schreiben gesperrt:
//      `Bootloader.verified` ist false und `flash()` bricht vor dem ersten Byte ab.
// Der Bootloader selbst (0x08000000-0x08001FFF) wird nie geschrieben, der Update-Modus bleibt also erreichbar.
import 'dart:typed_data';

import 'binx.dart';
import 'clone.dart';
import 'link.dart';

/// Das Protokoll des RA685-Bootloaders. Platzhalter, bis Mitschnitt, Update-Tool oder SWD-Dump es zeigen.
abstract class Bootloader {
  static const verified = false;
  static const why =
      'Das Update-Protokoll des RA685-Bootloaders ist noch nicht bestätigt. Schreiben bleibt gesperrt, damit nichts '
      'Halbes im Gerät landet. Backup und Update-Modus funktionieren schon.';

  Future<String?> hello(ByteLink link);
  Future<void> write(ByteLink link, FirmwareImage fw, void Function(double) progress);
}

enum FlashStep { idle, backup, update, writing, done, error }

class Ra685Flasher {
  final ByteLink link;
  final Bootloader? bootloader;
  Ra685Flasher(this.link, {this.bootloader});

  /// Schritt 1: ganzes EEPROM sichern. Gibt das Abbild zurück; der Aufrufer speichert es.
  Future<Uint8List> backup({void Function(double)? progress}) async {
    final c = Ra685Clone(link);
    await c.start();
    try {
      final img = await c.readAll(full: true, progress: progress);
      if (img[Ra685Clone.calStart] == 0xFF) {
        throw CloneError('Im Backup fehlt die Kalibrierung ab 0x1D00. Bitte noch einmal lesen.');
      }
      return img;
    } finally {
      await c.end();
    }
  }

  /// Schritt 2: in den Update-Modus
  Future<void> enterUpdate() async {
    final c = Ra685Clone(link);
    await c.start();
    await c.enterUpdate();
  }

  /// Schritt 3: schreiben. Ohne bestätigtes Protokoll wird nichts gesendet.
  Future<void> flash(FirmwareImage fw, {required Uint8List backup, void Function(double)? progress}) async {
    final p = fw.problem;
    if (p != null) throw CloneError(p);
    if (backup.length < Ra685Clone.eepromSize || backup[Ra685Clone.calStart] == 0xFF) {
      throw CloneError('Erst das EEPROM mit Kalibrierung sichern.');
    }
    if (!Bootloader.verified || bootloader == null) throw CloneError(Bootloader.why);
    await bootloader!.write(link, fw, progress ?? (_) {});
  }
}
