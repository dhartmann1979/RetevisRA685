// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Die N8schicht
//
// Ein simuliertes RA685 am Ende der Leitung: spricht das Programmierprotokoll wie die Firmware 01.005.
import 'dart:typed_data';

import 'package:n8_ra685_cps/src/link.dart';

class FakeRadio extends ByteLink {
  final Uint8List eeprom;
  final List<int> ident = [0x01, 0x36, 0x01, 0x74, 0x04, 0x00, 0x05, 0x20];
  bool programming = false;
  bool updateRequested = false;
  final List<int> writes = [];
  final List<int> _in = [];

  FakeRadio(this.eeprom);

  @override
  Future<void> write(List<int> data) async {
    _in.addAll(data);
    _process();
  }

  void _process() {
    while (_in.isNotEmpty) {
      final s = String.fromCharCodes(_in);
      if (s.startsWith('PROGROMWLTU')) {
        _in.removeRange(0, 11);
        programming = true;
        received([0x06]);
      } else if (_in[0] == 0x45) {
        _in.removeAt(0);
        programming = false;
      } else if (_in[0] == 0x46 && programming) {
        _in.removeAt(0);
        received(ident);
      } else if (_in[0] == 0x52 && _in.length >= 4) {
        final a = (_in[1] << 8) | _in[2], n = _in[3];
        _in.removeRange(0, 4);
        received([0x57, a >> 8, a & 0xFF, n, ...eeprom.sublist(a % 0x2000, a % 0x2000 + n)]);
      } else if (_in[0] == 0x57 && _in.length >= 4 && _in.length >= 4 + _in[3]) {
        final a = (_in[1] << 8) | _in[2], n = _in[3];
        eeprom.setRange(a, a + n, _in.sublist(4, 4 + n));
        writes.add(a);
        _in.removeRange(0, 4 + n);
        received([0x06]);
      } else if (s.startsWith('UUPDATE')) {
        _in.removeRange(0, 7);
        eeprom[0x1EA0] = 0x55;
        updateRequested = true;
      } else if (_in[0] == 0x52 || _in[0] == 0x57 || 'UUPDATE'.startsWith(s) || 'PROGROMWLTU'.startsWith(s)) {
        return; // wartet auf den Rest
      } else {
        _in.removeAt(0);
      }
    }
  }

  @override
  Future<void> close() async {}
}

/// Ein Abbild wie aus dem Gerät, mit drei Kanälen und Kalibrierdaten (synthetisch, kein echter Dump)
Uint8List sampleEeprom() {
  final e = Uint8List(0x2000)..fillRange(0, 0x2000, 0xFF);
  void chan(int n, List<int> rec, String name) {
    e.setRange((n - 1) * 16, n * 16, rec);
    final b = name.padRight(10).codeUnits;
    e.setRange(0x0C00 + (n - 1) * 16, 0x0C00 + (n - 1) * 16 + 10, b);
  }

  // 149,025 MHz simplex, nur Flags 0x40
  chan(1, [0x00, 0x25, 0x90, 0x14, 0x00, 0x25, 0x90, 0x14, 0, 0, 0, 0, 0, 0, 1, 0x40], 'Freenet 01');
  // 438,7875 MHz, kein Senden, Flags 0x44
  chan(2, [0x50, 0x87, 0x87, 0x43, 0xFF, 0xFF, 0xFF, 0xFF, 0, 0, 0, 0, 0, 0, 1, 0x44], 'DB0TEST');
  // 149,125 / 88,5 Hz TX-Ton
  chan(3, [0x50, 0x12, 0x91, 0x14, 0x50, 0x12, 0x91, 0x14, 0, 0, 0x75, 0x03, 0, 0, 1, 0x40], 'Ton 88.5');
  e.fillRange(0x1D00, 0x1D10, 0xA5); // "Kalibrierung"
  e.setRange(0x1FD0, 0x1FE0, [0x01, 0x01, 0x36, 0x01, 0x74, 0x01, 0x04, 0x00, 0x05, 0x20, 0x01, 0x02, 0x00, 0x02, 0x60, 0xFF]);
  return e;
}
