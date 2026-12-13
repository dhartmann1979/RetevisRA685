// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Die N8schicht
//
// Der Zustand der App: Verbindung, Codeplug, DualWatch, Backups und Firmware. Jede Aktion mit dem Funkgerät öffnet
// den Port, arbeitet und schließt ihn wieder, so bleibt das Kabel für andere Programme frei.
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'binx.dart';
import 'clone.dart';
import 'codeplug.dart';
import 'dualwatch.dart';
import 'flasher.dart';
import 'link.dart';

typedef LinkFactory = ByteLink Function(String port);

class LogLine {
  final DateTime at;
  final String text;
  final bool error;
  LogLine(this.text, {this.error = false}) : at = DateTime.now();
}

class AppState extends ChangeNotifier {
  final String dataDir;
  final LinkFactory openLink;
  AppState(this.dataDir, {LinkFactory? openLink})
      : openLink = openLink ?? ((port) => SerialLink.open(port, baud: Ra685Clone.baud)) {
    refreshPorts();
  }

  final List<LogLine> log = [];
  String status = '';
  bool busy = false;
  double? progress;

  List<String> ports = [];
  String? port;
  Uint8List? ident;

  Codeplug? codeplug;
  Uint8List? lastRead; // Stand im Gerät nach dem letzten Lesen/Schreiben
  bool dirty = false;
  DualWatch dualWatch = DualWatch();

  Uint8List? backup; // ganzes EEPROM mit Kalibrierung
  String? backupPath;

  FirmwareImage? firmware;
  FlashStep flashStep = FlashStep.idle;

  String get identHex => ident == null ? '' : hex(ident!);
  bool get connected => ident != null;

  void say(String text, {bool error = false}) {
    log.add(LogLine(text, error: error));
    status = text;
    notifyListeners();
  }

  void refreshPorts() {
    try {
      ports = SerialLink.ports();
    } catch (_) {
      ports = [];
    }
    if (port == null || !ports.contains(port)) {
      port = ports.where((p) => p.contains('USB') || p.contains('usbserial') || p.startsWith('COM')).firstOrNull ??
          ports.firstOrNull;
    }
    notifyListeners();
  }

  void selectPort(String? p) {
    port = p;
    notifyListeners();
  }

  Future<T?> _withLink<T>(String what, Future<T> Function(ByteLink) job) async {
    if (busy) return null;
    if (port == null) {
      say('Kein Port gewählt. Programmierkabel einstecken und unter Verbindung den Port wählen.', error: true);
      return null;
    }
    busy = true;
    progress = null;
    say('$what …');
    ByteLink? link;
    try {
      link = openLink(port!);
      return await job(link);
    } catch (e) {
      say('$what fehlgeschlagen: $e', error: true);
      return null;
    } finally {
      await link?.close();
      busy = false;
      progress = null;
      notifyListeners();
    }
  }

  void _progress(double v) {
    progress = v;
    notifyListeners();
  }

  /// Kennung abfragen
  Future<void> identify() => _withLink('Funkgerät abfragen', (l) async {
        final c = Ra685Clone(l);
        ident = await c.start();
        await c.end();
        say('RA685 gefunden, Kennung ${hex(ident!)}.');
      });

  /// Liest immer das ganze EEPROM: das ist zugleich das Backup mit Kalibrierung
  Future<void> readRadio() => _withLink('Codeplug lesen', (l) async {
        final c = Ra685Clone(l);
        ident = await c.start();
        try {
          final img = await c.readAll(full: true, progress: _progress);
          codeplug = Codeplug(Uint8List.fromList(img));
          lastRead = Uint8List.fromList(img);
          dirty = false;
          await _keepBackup(img);
          say('Codeplug gelesen: ${codeplug!.all.length} Kanäle. Backup: ${p.basename(backupPath!)}.');
        } finally {
          await c.end();
        }
      });

  Future<void> writeRadio() async {
    final cp = codeplug;
    if (cp == null) return say('Erst einen Codeplug laden oder vom Gerät lesen.', error: true);
    await _withLink('Codeplug schreiben', (l) async {
      final c = Ra685Clone(l);
      ident = await c.start();
      try {
        final n = await c.writeCodeplug(cp.image, before: lastRead, progress: _progress);
        lastRead = Uint8List.fromList(cp.image);
        dirty = false;
        say('Codeplug geschrieben ($n Blöcke geändert). Kalibrierung und Kennung wurden nicht angefasst.');
      } finally {
        await c.end();
      }
    });
  }

  Future<void> _keepBackup(Uint8List img) async {
    backup = Uint8List.fromList(img);
    final dir = Directory(p.join(dataDir, 'backups'))..createSync(recursive: true);
    final ts = DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
    final f = File(p.join(dir.path, 'ra685_eeprom_$ts.bin'));
    await f.writeAsBytes(img, flush: true);
    backupPath = f.path;
  }

  List<File> get backups {
    final d = Directory(p.join(dataDir, 'backups'));
    if (!d.existsSync()) return [];
    return d.listSync().whereType<File>().where((f) => f.path.endsWith('.bin')).toList()
      ..sort((a, b) => b.path.compareTo(a.path));
  }

  /// Ein gespeichertes Abbild (8 KiB Backup oder 7 KiB Codeplug) als Codeplug öffnen
  void openImage(String name, List<int> bytes) {
    if (bytes.length < Ra685Clone.readEnd) {
      return say('$name ist kein RA685-Abbild (${bytes.length} Byte).', error: true);
    }
    final img = Uint8List(Ra685Clone.eepromSize)..fillRange(0, Ra685Clone.eepromSize, 0xFF);
    img.setRange(0, bytes.length.clamp(0, img.length), bytes);
    codeplug = Codeplug(img);
    dirty = true;
    if (bytes.length >= Ra685Clone.eepromSize && img[Ra685Clone.calStart] != 0xFF) backup ??= Uint8List.fromList(img);
    say('$name geöffnet: ${codeplug!.all.length} Kanäle.');
  }

  void changed() {
    dirty = true;
    notifyListeners();
  }

  void setFirmware(String name, List<int> bytes) {
    final fw = FirmwareImage.fromFile(name, bytes);
    firmware = fw;
    final pr = fw.problem;
    say(pr == null ? '$name geladen: ${fw.size} Byte, passt nach 0x08002000.' : '$name: $pr', error: pr != null);
  }

  Future<void> backupNow() => _withLink('EEPROM sichern', (l) async {
        flashStep = FlashStep.backup;
        final img = await Ra685Flasher(l).backup(progress: _progress);
        await _keepBackup(img);
        codeplug ??= Codeplug(Uint8List.fromList(img));
        lastRead ??= Uint8List.fromList(img);
        flashStep = FlashStep.idle;
        say('EEPROM mit Kalibrierung gesichert: ${p.basename(backupPath!)}.');
      });

  Future<void> enterUpdate() => _withLink('Update-Modus', (l) async {
        if (backup == null) throw CloneError('Erst das EEPROM sichern.');
        await Ra685Flasher(l).enterUpdate();
        flashStep = FlashStep.update;
        say('Das Gerät startet den Bootloader. Das Display bleibt dabei meist dunkel.');
      });

  Future<void> flash() async {
    final fw = firmware;
    if (fw == null) return say('Erst eine Firmware wählen.', error: true);
    await _withLink('Firmware schreiben', (l) async {
      flashStep = FlashStep.writing;
      try {
        await Ra685Flasher(l).flash(fw, backup: backup ?? Uint8List(0), progress: _progress);
        flashStep = FlashStep.done;
      } catch (_) {
        flashStep = FlashStep.error;
        rethrow;
      }
    });
  }
}
