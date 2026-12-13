// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Die N8schicht
//
// DualWatch für die N8-RA685-Firmware, nach dem Konzept der N8-GD-88 (docs/ux/dual-watch.md dort): zwei Kanäle A und
// B, beide gleich groß, einer ist gewählt und PTT sendet auf ihm. Das RA685 hat einen Empfänger, also wechselt er
// zwischen A und B. Die Einstellungen sind ein 16-Byte-Block für die N8-Firmware. Wo er im EEPROM liegt, legt die
// Firmware fest (`DualWatch.eepromAddr`, bis dahin null): solange schreibt die CPS ihn nicht ins Gerät, sondern
// speichert ihn nur im Projekt.
import 'dart:typed_data';

enum DwMode { alternate, priorityA, priorityB }

enum DwPtt { selected, lastHeard }

enum DwLayout { equal, selectedLarge }

class DualWatch {
  /// Adresse des N8-Blocks im EEPROM; null, solange die Firmware ihn nicht festgelegt hat
  static const int? eepromAddr = null;
  static const magic = 0xD8; // erstes Byte des Blocks: "DualWatch, Version 1"
  static const vfo = 0; // Kanalnummer 0 = VFO

  bool enabled;
  int chanA, chanB;
  DwMode mode;
  int scanMs; // wie oft der Empfänger zum anderen Kanal wechselt
  int holdS; // Halten nach Signalende, 0 = bis der Träger weg ist
  DwPtt ptt;
  int talkBackS; // Rückruf-Fenster, 0 = aus
  DwLayout layout;
  bool startOnPower;

  DualWatch({
    this.enabled = true,
    this.chanA = 1,
    this.chanB = 2,
    this.mode = DwMode.alternate,
    this.scanMs = 250,
    this.holdS = 3,
    this.ptt = DwPtt.selected,
    this.talkBackS = 10,
    this.layout = DwLayout.equal,
    this.startOnPower = true,
  });

  static const scanChoices = [250, 500, 1000];
  static const holdChoices = [3, 5, 0];
  static const talkBackChoices = [10, 5, 20, 0];

  String? check(Set<int> usedChannels) {
    if (chanA == chanB && chanA != vfo) return 'A und B dürfen nicht derselbe Kanal sein.';
    if (chanA != vfo && !usedChannels.contains(chanA)) return 'Kanal A ($chanA) ist leer.';
    if (chanB != vfo && !usedChannels.contains(chanB)) return 'Kanal B ($chanB) ist leer.';
    return null;
  }

  Uint8List toBytes() {
    final b = Uint8List(16)..fillRange(0, 16, 0xFF);
    b[0] = magic;
    b[1] = (enabled ? 1 : 0) | (startOnPower ? 2 : 0) | (layout == DwLayout.selectedLarge ? 4 : 0);
    b[2] = chanA;
    b[3] = chanB;
    b[4] = mode.index;
    b[5] = scanMs ~/ 10 & 0xFF;
    b[6] = (scanMs ~/ 10) >> 8;
    b[7] = holdS;
    b[8] = ptt.index;
    b[9] = talkBackS;
    return b;
  }

  static DualWatch? fromBytes(List<int> b) {
    if (b.length < 10 || b[0] != magic) return null;
    int pick(int v, int n) => v < n ? v : 0;
    return DualWatch(
      enabled: b[1] & 1 != 0,
      startOnPower: b[1] & 2 != 0,
      layout: b[1] & 4 != 0 ? DwLayout.selectedLarge : DwLayout.equal,
      chanA: b[2],
      chanB: b[3],
      mode: DwMode.values[pick(b[4], DwMode.values.length)],
      scanMs: (b[5] | (b[6] << 8)) * 10,
      holdS: b[7],
      ptt: DwPtt.values[pick(b[8], DwPtt.values.length)],
      talkBackS: b[9],
    );
  }
}
