// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Die N8schicht
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:n8_ra685_cps/src/binx.dart';
import 'package:n8_ra685_cps/src/clone.dart';
import 'package:n8_ra685_cps/src/codeplug.dart';
import 'package:n8_ra685_cps/src/dualwatch.dart';
import 'package:n8_ra685_cps/src/flasher.dart';
import 'package:n8_ra685_cps/src/lcd.dart';
import 'package:n8_ra685_cps/src/state.dart';

import 'fake_radio.dart';

void main() {
  group('BCD', () {
    test('Frequenzen wie im Gerät', () {
      expect(bcdToHz([0x00, 0x25, 0x90, 0x14]), 149025000);
      expect(bcdToHz([0x25, 0x06, 0x60, 0x44]), 446006250);
      expect(bcdToHz([0xFF, 0xFF, 0xFF, 0xFF]), isNull);
      expect(hzToBcd(446006250), [0x25, 0x06, 0x60, 0x44]);
      expect(hzToBcd(null), [0xFF, 0xFF, 0xFF, 0xFF]);
    });
  });

  group('Codeplug', () {
    test('liest Kanäle, Namen und Töne', () {
      final cp = Codeplug(sampleEeprom());
      final all = cp.all;
      expect(all.length, 3);
      expect(all[0].name, 'Freenet 01');
      expect(all[0].rxHz, 149025000);
      expect(all[0].txLabel, 'simplex');
      expect(all[1].rxOnly, isTrue);
      expect(all[1].flags, 0x44);
      expect(all[2].txTone.toString(), '88,5 Hz');
      expect(cp.hasCalibration, isTrue);
    });

    test('Schreiben eines Kanals ändert nur seine 32 Byte', () {
      final before = sampleEeprom();
      final cp = Codeplug(Uint8List.fromList(before));
      final c = cp.channel(1)!
        ..name = 'ANRUF 2M'
        ..rxHz = 145500000
        ..txHz = 145500000;
      cp.setChannel(c);
      var changed = 0;
      for (var i = 0; i < before.length; i++) {
        if (before[i] != cp.image[i]) {
          changed++;
          expect(i < 16 || (i >= 0x0C00 && i < 0x0C10), isTrue, reason: 'Byte 0x${i.toRadixString(16)}');
        }
      }
      expect(changed, greaterThan(0));
      expect(cp.channel(1)!.name, 'ANRUF 2M');
      expect(cp.channel(1)!.extra, [0, 0, 1, 0x40]);
    });
  });

  group('Protokoll', () {
    test('liest 8 KiB und schreibt nur bis 0x1C1F', () async {
      final radio = FakeRadio(sampleEeprom());
      final c = Ra685Clone(radio);
      expect(await c.start(), radio.ident);
      final img = await c.readAll();
      expect(img, radio.eeprom);
      final cp = Codeplug(Uint8List.fromList(img));
      cp.setChannel(cp.channel(3)!..name = 'GEAENDERT');
      cp.image.fillRange(0x1D00, 0x2000, 0); // darf nie ins Gerät
      final n = await c.writeCodeplug(cp.image, before: img);
      expect(n, 1); // nur der Namensblock 0x0C20
      expect(radio.writes, [0x0C20]);
      expect(radio.eeprom[0x1D00], 0xA5);
      await expectLater(c.writeBlockAt(0x1D00, List.filled(32, 0)), throwsA(isA<CloneError>()));
    });

    test('Update-Modus setzt das Flag', () async {
      final radio = FakeRadio(sampleEeprom());
      await Ra685Flasher(radio).enterUpdate();
      expect(radio.updateRequested, isTrue);
      expect(radio.eeprom[0x1EA0], 0x55);
    });
  });

  group('Firmware', () {
    Uint8List fakeApp() {
      final b = Uint8List(4096);
      b.buffer.asByteData().setUint32(0, 0x20001390, Endian.little);
      b.buffer.asByteData().setUint32(4, 0x08002255, Endian.little);
      b.setRange(0x800, 0x804, [0x01, 0x36, 0x01, 0x74]);
      return b;
    }

    test('binX wird dekodiert und geprüft', () {
      final fw = FirmwareImage.fromFile('RA685.binX', FirmwareImage.xor(fakeApp()));
      expect(fw.wasBinX, isTrue);
      expect(fw.problem, isNull);
      expect(fw.initialSp, 0x20001390);
      expect(fw.hasStockIdent, isTrue);
      expect(FirmwareImage.fromFile('x.bin', FirmwareImage.xor(fakeApp())).wasBinX, isTrue);
      expect(FirmwareImage.fromFile('x.bin', Uint8List(100)).problem, isNotNull);
    });

    test('Schreiben bleibt gesperrt, solange das Protokoll offen ist', () async {
      final radio = FakeRadio(sampleEeprom());
      final fw = FirmwareImage.fromFile('n8.bin', fakeApp());
      expect(Bootloader.verified, isFalse);
      await expectLater(Ra685Flasher(radio).flash(fw, backup: radio.eeprom), throwsA(isA<CloneError>()));
      await expectLater(Ra685Flasher(radio).flash(fw, backup: Uint8List(0)), throwsA(isA<CloneError>()));
    });
  });

  test('DualWatch-Block hin und zurück', () {
    final dw = DualWatch(chanA: 5, chanB: 0, mode: DwMode.priorityB, scanMs: 500, ptt: DwPtt.lastHeard, talkBackS: 20);
    final back = DualWatch.fromBytes(dw.toBytes())!;
    expect([back.chanA, back.chanB, back.mode, back.scanMs, back.ptt, back.talkBackS],
        [5, 0, DwMode.priorityB, 500, DwPtt.lastHeard, 20]);
    expect(DualWatch(chanA: 3, chanB: 3).check({3}), isNotNull);
    expect(DualWatch(chanA: 1, chanB: 2).check({1, 2}), isNull);
  });

  test('DualWatch-Display zeichnet beide Kanäle', () {
    final l = drawDualWatch(const DwPane('1 ANRUF 2M', '145.500', 'H'), const DwPane('7 DB0XYZ', '439.075', 'L'),
        scene: DwScene.rxB);
    expect(l.at(0, 9), isTrue); // gewählter Reiter A gefüllt
    expect(l.at(5, 40), isFalse); // B nur umrandet
    expect(l.px.where((p) => p).length, greaterThan(1000));
  });

  test('AppState: Lesen legt ein Backup an, Schreiben schont die Kalibrierung', () async {
    final dir = Directory.systemTemp.createTempSync('ra685');
    final radio = FakeRadio(sampleEeprom());
    final s = AppState(dir.path, openLink: (_) => radio)..port = 'sim';
    await s.readRadio();
    expect(s.codeplug!.all.length, 3);
    expect(s.backups.length, 1);
    s.codeplug!.setChannel(s.codeplug!.channel(1)!..rxHz = 149037500);
    await s.writeRadio();
    expect(radio.writes, [0x0000]);
    dir.deleteSync(recursive: true);
  });
}
