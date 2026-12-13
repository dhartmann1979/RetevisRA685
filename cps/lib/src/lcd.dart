// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Die N8schicht
//
// Ein 128x64-Display im Speicher und die DualWatch-Bildschirme der N8-RA685-Firmware, so wie die CPS sie in der
// Vorschau zeigt (128x64 monochrom, ST7565/UC1701-artig, aus der Originalfirmware bestätigt). Gleiche Aufteilung wie die
// Entwürfe (docs/mockups): Statusleiste 0-8, A 9-31, Trennlinie 32, B 34-56, Fußzeile 57-63.
import 'font5x7.dart';

class Lcd {
  static const w = 128, h = 64;
  final List<bool> px = List.filled(w * h, false);

  bool at(int x, int y) => px[y * w + x];
  void set(int x, int y, [bool on = true]) {
    if (x >= 0 && x < w && y >= 0 && y < h) px[y * w + x] = on;
  }

  void fill(int x0, int y0, int x1, int y1, [bool on = true]) {
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        set(x, y, on);
      }
    }
  }

  void rect(int x0, int y0, int x1, int y1, [bool on = true]) {
    for (var x = x0; x <= x1; x++) {
      set(x, y0, on);
      set(x, y1, on);
    }
    for (var y = y0; y <= y1; y++) {
      set(x0, y, on);
      set(x1, y, on);
    }
  }

  void dots(int x0, int x1, int y) {
    for (var x = x0; x <= x1; x += 2) {
      set(x, y);
    }
  }

  static const _map = {'ä': 0x10, 'ö': 0x11, 'ü': 0x12, 'Ä': 0x01, 'Ö': 0x02, 'Ü': 0x03, '→': 0x13};

  static int textWidth(String t, {int scale = 1}) => t.isEmpty ? 0 : (t.length * 6 - 1) * scale;

  int text(int x, int y, String t, {bool on = true, int scale = 1}) {
    for (final ch in t.split('')) {
      final code = _map[ch] ?? (ch.codeUnitAt(0) < 128 ? ch.codeUnitAt(0) : 0x3F);
      final g = font5x7[code];
      for (var c = 0; c < 5; c++) {
        for (var r = 0; r < 7; r++) {
          if (g[c] & (1 << r) != 0) fill(x + c * scale, y + r * scale, x + c * scale + scale - 1, y + r * scale + scale - 1, on);
        }
      }
      x += 6 * scale;
    }
    return x;
  }

  /// Weiße Schrift auf schwarzem Feld, 9 Pixel hoch
  int pill(int x, int y, String t) {
    final tw = textWidth(t);
    fill(x, y, x + tw + 3, y + 8);
    text(x + 2, y + 1, t, on: false);
    return x + tw + 4;
  }
}

/// Was die Vorschau eines Kanals braucht
class DwPane {
  final String label; // "1 ANRUF 2M" oder "VFO"
  final String freq; // "145.500"
  final String tag; // "H", "L", "5W"
  const DwPane(this.label, this.freq, this.tag);
}

enum DwScene { ready, rxB, txA, talkBack }

/// Zeichnet den DualWatch-Bildschirm
Lcd drawDualWatch(DwPane a, DwPane b, {DwScene scene = DwScene.ready, bool selectedA = true, String battery = '72%'}) {
  final l = Lcd();
  final head = switch (scene) {
    DwScene.rxB => 'EMPFANG B',
    DwScene.txA => 'SENDEN A',
    _ => 'DW',
  };
  // Statusleiste: erstes Feld hell, Rest invertiert
  l.fill(0, 0, 127, 8);
  final hw = Lcd.textWidth(head);
  l.fill(1, 0, hw + 4, 8, false);
  l.text(3, 1, head);
  var x = hw + 7;
  for (final t in ['FM', 'AFU']) {
    x = l.text(x, 1, t, on: false) + 4;
  }
  l.text(127 - 9 - Lcd.textWidth(battery), 1, battery, on: false);
  l.rect(121, 2, 125, 7, false);
  l.fill(122, 1, 124, 1, false);

  void pane(int y, String letter, bool sel, DwPane p) {
    if (sel) {
      l.fill(0, y - 1, 9, y + 21);
      l.text(3, y + 7, letter, on: false);
    } else {
      l.rect(0, y - 1, 9, y + 21);
      l.text(3, y + 7, letter);
    }
    l.text(13, y, p.label.length > 16 ? p.label.substring(0, 16) : p.label);
    l.text(127 - Lcd.textWidth(p.tag), y, p.tag);
    l.text(13, y + 8, p.freq, scale: 2);
  }

  pane(10, 'A', selectedA, a);
  l.dots(12, 127, 32);
  pane(35, 'B', !selectedA, b);

  switch (scene) {
    case DwScene.ready:
      final w = Lcd.textWidth('MENU');
      l.fill(0, 57, w + 3, 63);
      l.text(2, 57, 'MENU', on: false);
      l.text(w + 8, 57, 'A/B');
      l.text(127 - Lcd.textWidth('DW AUS'), 57, 'DW AUS');
    case DwScene.rxB:
      l.fill(100, 44, 127, 52, false);
      l.pill(103, 44, 'RX');
      l.text(0, 57, 'S');
      for (var i = 0; i < 10; i++) {
        i < 7 ? l.fill(8 + i * 6, 57, 12 + i * 6, 63) : l.rect(8 + i * 6, 57, 12 + i * 6, 63);
      }
      l.text(70, 57, 'S7');
      l.text(127 - Lcd.textWidth('-89dBm'), 57, '-89dBm');
    case DwScene.txA:
      l.fill(100, 19, 127, 27, false);
      l.pill(103, 19, 'TX');
      l.text(0, 57, 'TOT');
      l.rect(22, 57, 100, 63);
      l.fill(23, 58, 40, 62);
      l.text(104, 57, '164s');
    case DwScene.talkBack:
      final w = Lcd.textWidth('PTT→B');
      l.fill(0, 57, w + 3, 63);
      l.text(2, 57, 'PTT→B', on: false);
      l.text(w + 8, 57, 'Rückruf 8s');
  }
  return l;
}
