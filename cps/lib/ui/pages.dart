// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Die N8schicht
//
// Die Seiten der RA685-CPS: Übersicht, Verbindung, Kanäle, DualWatch, Firmware flashen, Backups, Über.
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../src/codeplug.dart';
import '../src/dualwatch.dart';
import '../src/flasher.dart';
import '../src/lcd.dart';
import '../src/state.dart';
import 'flash_display.dart';
import 'lcd_view.dart';
import 'theme.dart';

class PageFrame extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const PageFrame({super.key, required this.title, required this.children});
  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          for (final c in children) ...[c, const SizedBox(height: 16)],
        ],
      );
}

/// Zwei Spalten ab 1000 Pixel Breite, sonst untereinander
class TwoCols extends StatelessWidget {
  final Widget left, right;
  const TwoCols(this.left, this.right, {super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) => c.maxWidth < 1000
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [left, const SizedBox(height: 16), right])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: left),
                const SizedBox(width: 16),
                Expanded(child: right),
              ]),
      );
}

Future<(String, List<int>)?> pickFile(String title, List<String> ext) async {
  final r = await FilePicker.platform.pickFiles(dialogTitle: title, type: FileType.custom, allowedExtensions: ext);
  final path = r?.files.single.path;
  if (path == null) return null;
  return (p.basename(path), await File(path).readAsBytes());
}

Widget codeplugBlock(AppState s) => N8Block(
      title: 'Codeplug im Funkgerät',
      icon: Icons.settings_input_antenna,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 12, runSpacing: 8, children: [
          FilledButton.icon(
              onPressed: s.busy ? null : s.readRadio, icon: const Icon(Icons.download), label: const Text('Vom Gerät laden')),
          FilledButton.icon(
              onPressed: s.busy || s.codeplug == null ? null : s.writeRadio,
              icon: const Icon(Icons.upload),
              label: const Text('Zum Gerät schreiben')),
          OutlinedButton.icon(
            onPressed: s.busy
                ? null
                : () async {
                    final f = await pickFile('Codeplug oder Backup öffnen', ['bin']);
                    if (f != null) s.openImage(f.$1, f.$2);
                  },
            icon: const Icon(Icons.folder_open),
            label: const Text('Datei öffnen …'),
          ),
        ]),
        if (s.progress != null) ...[const SizedBox(height: 10), LinearProgressIndicator(value: s.progress)],
        const SizedBox(height: 10),
        Text(
          'Funkgerät normal einschalten und per Programmierkabel anschließen. Gelesen wird das ganze EEPROM (8 KiB) und '
          'als Backup gespeichert. Geschrieben werden nur Kanäle und Einstellungen bis 0x1C1F, nie die Kalibrierung.',
          style: const TextStyle(color: n8Dim),
        ),
      ]),
    );

// ---------------------------------------------------------------- Übersicht

class HomePage extends StatelessWidget {
  final AppState s;
  final void Function(String) go;
  const HomePage({super.key, required this.s, required this.go});
  @override
  Widget build(BuildContext context) {
    final cp = s.codeplug;
    return PageFrame(title: 'Übersicht', children: [
      TwoCols(
        N8Block(
          title: 'Funkgerät',
          icon: Icons.radio,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.connected ? 'RA685 · Kennung ${s.identHex}' : 'Noch nicht abgefragt'),
            const SizedBox(height: 4),
            Text(cp == null ? 'Kein Codeplug geladen' : '${cp.all.length} von ${Codeplug.channels} Kanälen belegt',
                style: const TextStyle(color: n8Dim)),
            const SizedBox(height: 12),
            Wrap(spacing: 10, children: [
              FilledButton(onPressed: s.busy ? null : s.identify, child: const Text('Abfragen')),
              OutlinedButton(onPressed: () => go('kanaele'), child: const Text('Kanäle')),
              OutlinedButton(onPressed: () => go('dualwatch'), child: const Text('DualWatch')),
            ]),
          ]),
        ),
        N8Block(
          title: 'DualWatch-Vorschau',
          icon: Icons.view_agenda_outlined,
          child: LcdView(drawDualWatch(_pane(s, s.dualWatch.chanA, 'H'), _pane(s, s.dualWatch.chanB, 'L'))),
        ),
      ),
      const N8Note(
          'Die N8-Firmware fürs RA685 ist im Aufbau. Diese App liest und schreibt schon den Codeplug der Originalfirmware '
          'und sichert das EEPROM mit Kalibrierung. Das Flashen wird freigeschaltet, sobald das Update-Protokoll '
          'bestätigt ist.'),
    ]);
  }
}

DwPane _pane(AppState s, int n, String tag) {
  if (n == DualWatch.vfo) return const DwPane('VFO', '145.500', '12.5K');
  final c = s.codeplug?.channel(n);
  if (c == null) return DwPane('$n LEER', '---.---', tag);
  final f = (c.rxHz / 1e6).toStringAsFixed(3);
  return DwPane('$n ${c.name.toUpperCase()}', f, c.rxOnly ? 'RX' : tag);
}

// ---------------------------------------------------------------- Verbindung

class ConnectPage extends StatelessWidget {
  final AppState s;
  const ConnectPage({super.key, required this.s});
  @override
  Widget build(BuildContext context) => PageFrame(title: 'Verbindung', children: [
        N8Block(
          title: 'Programmierkabel',
          icon: Icons.usb,
          actions: [IconButton(onPressed: s.refreshPorts, icon: const Icon(Icons.refresh), tooltip: 'Ports neu suchen')],
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            DropdownButton<String>(
              value: s.port,
              isExpanded: true,
              hint: const Text('Kein serieller Port gefunden'),
              items: [for (final pt in s.ports) DropdownMenuItem(value: pt, child: Text(pt))],
              onChanged: s.selectPort,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
                onPressed: s.busy ? null : s.identify, icon: const Icon(Icons.search), label: const Text('Funkgerät abfragen')),
            const SizedBox(height: 12),
            Text(s.connected ? 'Kennung: ${s.identHex}' : '9600 Baud, K-Stecker (Kenwood-Belegung).',
                style: const TextStyle(color: n8Dim)),
          ]),
        ),
      ]);
}

// ---------------------------------------------------------------- Kanäle

class KanaelePage extends StatelessWidget {
  final AppState s;
  const KanaelePage({super.key, required this.s});
  @override
  Widget build(BuildContext context) {
    final list = s.codeplug?.all ?? const <Channel>[];
    final dw = s.dualWatch;
    return PageFrame(title: 'Kanäle', children: [
      codeplugBlock(s),
      N8Block(
        title: '${list.length} von ${Codeplug.channels} Kanälen',
        icon: Icons.radio,
        actions: [
          TextButton.icon(
              onPressed: s.codeplug == null ? null : () => _edit(context, s, null),
              icon: const Icon(Icons.add),
              label: const Text('Neuer Kanal')),
        ],
        child: list.isEmpty
            ? const Text('Noch keine Kanäle. Lies das Gerät aus oder öffne ein Backup.')
            : SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columnSpacing: 22,
                  columns: const [
                    DataColumn(label: Text('Nr')),
                    DataColumn(label: Text('Name')),
                    DataColumn(label: Text('RX MHz')),
                    DataColumn(label: Text('TX')),
                    DataColumn(label: Text('Ton RX')),
                    DataColumn(label: Text('Ton TX')),
                    DataColumn(label: Text('Flags')),
                    DataColumn(label: Text('DualWatch')),
                  ],
                  rows: [
                    for (final c in list)
                      DataRow(onSelectChanged: (_) => _edit(context, s, c), cells: [
                        DataCell(Text('${c.number}', style: const TextStyle(color: n8Dim))),
                        DataCell(Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                        DataCell(Text(Channel.mhz(c.rxHz), style: const TextStyle(fontFamily: 'monospace'))),
                        DataCell(Text(c.txLabel)),
                        DataCell(Text('${c.rxTone}')),
                        DataCell(Text('${c.txTone}')),
                        DataCell(Text('0x${c.flags.toRadixString(16).padLeft(2, '0')}', style: const TextStyle(color: n8Dim))),
                        DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
                          _abChip(s, c.number, 'A', dw.chanA == c.number, () => dw.chanA = c.number),
                          const SizedBox(width: 6),
                          _abChip(s, c.number, 'B', dw.chanB == c.number, () => dw.chanB = c.number),
                        ])),
                      ]),
                  ],
                ),
              ),
      ),
    ]);
  }

  Widget _abChip(AppState s, int n, String l, bool on, VoidCallback set) => ChoiceChip(
        label: Text(l),
        selected: on,
        visualDensity: VisualDensity.compact,
        onSelected: (_) {
          set();
          s.changed();
        },
      );

  Future<void> _edit(BuildContext context, AppState s, Channel? c) async {
    final cp = s.codeplug!;
    final free = [for (var n = 1; n <= Codeplug.channels; n++) if (cp.channel(n) == null) n];
    if (c == null && free.isEmpty) return s.say('Alle 128 Kanäle sind belegt.', error: true);
    final ch = c ?? Channel(number: free.first, name: 'NEU', rxHz: 145500000, txHz: 145500000);
    final name = TextEditingController(text: ch.name);
    final rx = TextEditingController(text: Channel.mhz(ch.rxHz));
    final tx = TextEditingController(text: ch.txHz == null ? '' : Channel.mhz(ch.txHz!));
    final ok = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Kanal ${ch.number}'),
        content: SizedBox(
          width: 380,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, maxLength: Codeplug.nameLen, decoration: const InputDecoration(labelText: 'Name')),
            const SizedBox(height: 8),
            TextField(controller: rx, decoration: const InputDecoration(labelText: 'RX in MHz')),
            const SizedBox(height: 8),
            TextField(controller: tx, decoration: const InputDecoration(labelText: 'TX in MHz (leer = nur Empfang)')),
          ]),
        ),
        actions: [
          if (c != null) TextButton(onPressed: () => Navigator.pop(ctx, 'del'), child: const Text('Löschen')),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'ok'), child: const Text('Übernehmen')),
        ],
      ),
    );
    if (ok == 'del') {
      cp.clearChannel(ch.number);
      return s.changed();
    }
    if (ok != 'ok') return;
    int? hz(String t) {
      final v = double.tryParse(t.trim().replaceAll(',', '.'));
      return v == null ? null : (v * 1e6).round();
    }
    final r = hz(rx.text);
    if (r == null || r < 100000000 || r > 520000000) return s.say('RX-Frequenz ungültig.', error: true);
    ch
      ..name = name.text
      ..rxHz = r
      ..txHz = tx.text.trim().isEmpty ? null : hz(tx.text);
    cp.setChannel(ch);
    s.changed();
  }
}

// ---------------------------------------------------------------- DualWatch

class DualWatchPage extends StatefulWidget {
  final AppState s;
  const DualWatchPage({super.key, required this.s});
  @override
  State<DualWatchPage> createState() => _DualWatchPageState();
}

class _DualWatchPageState extends State<DualWatchPage> {
  DwScene scene = DwScene.ready;

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final dw = s.dualWatch;
    final chans = s.codeplug?.all ?? const <Channel>[];
    final used = {for (final c in chans) c.number};
    void upd(VoidCallback f) {
      f();
      s.changed();
    }

    DropdownButton<int> chanPick(int v, void Function(int) set) => DropdownButton<int>(
          value: v == DualWatch.vfo || used.contains(v) ? v : null,
          isExpanded: true,
          hint: Text('Kanal $v (nicht im Codeplug)'),
          items: [
            const DropdownMenuItem(value: DualWatch.vfo, child: Text('VFO')),
            for (final c in chans)
              DropdownMenuItem(value: c.number, child: Text('${c.number} · ${c.name} · ${Channel.mhz(c.rxHz, digits: 4)} MHz')),
          ],
          onChanged: (n) => upd(() => set(n!)),
        );

    Widget row(String label, Widget ctrl, [String? hint]) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 180, child: Padding(padding: const EdgeInsets.only(top: 10), child: Text(label))),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ctrl,
                if (hint != null) Text(hint, style: const TextStyle(color: n8Dim, fontSize: 12)),
              ]),
            ),
          ]),
        );

    final problem = dw.check(used);
    return PageFrame(title: 'DualWatch', children: [
      TwoCols(
        N8Block(
          title: 'DualWatch',
          icon: Icons.view_agenda_outlined,
          child: Column(children: [
            row('DualWatch', SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Ein, auch nach dem Einschalten'),
              value: dw.enabled && dw.startOnPower,
              onChanged: (v) => upd(() => dw
                ..enabled = v
                ..startOnPower = v),
            )),
            row('Kanal A', chanPick(dw.chanA, (n) => dw.chanA = n)),
            row('Kanal B', chanPick(dw.chanB, (n) => dw.chanB = n)),
            row(
                'Modus',
                SegmentedButton<DwMode>(
                  segments: const [
                    ButtonSegment(value: DwMode.alternate, label: Text('Wechsel A/B')),
                    ButtonSegment(value: DwMode.priorityA, label: Text('Priorität A')),
                    ButtonSegment(value: DwMode.priorityB, label: Text('Priorität B')),
                  ],
                  selected: {dw.mode},
                  onSelectionChanged: (v) => upd(() => dw.mode = v.first),
                ),
                'Priorität: der Prio-Kanal wird öfter abgefragt'),
            row(
                'Abfrage',
                DropdownButton<int>(
                  value: dw.scanMs,
                  items: [for (final v in DualWatch.scanChoices) DropdownMenuItem(value: v, child: Text('alle $v ms'))],
                  onChanged: (v) => upd(() => dw.scanMs = v!),
                ),
                'Wie oft der Empfänger zum anderen Kanal wechselt'),
            row(
                'Halten nach Signal',
                DropdownButton<int>(
                  value: dw.holdS,
                  items: [
                    for (final v in DualWatch.holdChoices)
                      DropdownMenuItem(value: v, child: Text(v == 0 ? 'bis der Träger weg ist' : '$v s')),
                  ],
                  onChanged: (v) => upd(() => dw.holdS = v!),
                )),
            row(
                'PTT sendet auf',
                SegmentedButton<DwPtt>(
                  segments: const [
                    ButtonSegment(value: DwPtt.selected, label: Text('Gewählter Kanal')),
                    ButtonSegment(value: DwPtt.lastHeard, label: Text('Zuletzt gehört')),
                  ],
                  selected: {dw.ptt},
                  onSelectionChanged: (v) => upd(() => dw.ptt = v.first),
                )),
            row(
                'Rückruf-Fenster',
                DropdownButton<int>(
                  value: dw.talkBackS,
                  items: [
                    for (final v in DualWatch.talkBackChoices) DropdownMenuItem(value: v, child: Text(v == 0 ? 'aus' : '$v s')),
                  ],
                  onChanged: (v) => upd(() => dw.talkBackS = v!),
                ),
                'So lange sendet PTT nach einem Ruf auf dem anderen Kanal dorthin'),
            if (problem != null) N8Note(problem, color: n8Warn, icon: Icons.warning_amber),
          ]),
        ),
        N8Block(
          title: 'Vorschau am Gerät',
          icon: Icons.radio,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final (sc, l) in const [
                (DwScene.ready, 'Bereit'),
                (DwScene.rxB, 'Empfang auf B'),
                (DwScene.txA, 'Senden auf A'),
                (DwScene.talkBack, 'Rückruf-Fenster'),
              ])
                ChoiceChip(label: Text(l), selected: scene == sc, onSelected: (_) => setState(() => scene = sc)),
            ]),
            const SizedBox(height: 12),
            LcdView(drawDualWatch(_pane(s, dw.chanA, 'H'), _pane(s, dw.chanB, 'L'), scene: scene)),
            const SizedBox(height: 12),
            const N8Note(
                'Das RA685 hat einen Empfänger. DualWatch wechselt deshalb zwischen A und B, und ein kurzer Ruf auf dem '
                'anderen Kanal kann verpasst werden. Die Einstellungen gelten für die N8-Firmware; die Originalfirmware '
                'ignoriert sie.'),
          ]),
        ),
      ),
      codeplugBlock(s),
    ]);
  }
}

// ---------------------------------------------------------------- Firmware flashen

class FlashPage extends StatelessWidget {
  final AppState s;
  const FlashPage({super.key, required this.s});

  @override
  Widget build(BuildContext context) {
    final fw = s.firmware;
    final state = switch (s.flashStep) {
      FlashStep.writing => FlashLineState.writing,
      FlashStep.done => FlashLineState.done,
      FlashStep.error => FlashLineState.error,
      _ => fw == null ? FlashLineState.open : FlashLineState.ready,
    };
    final next = s.backup == null
        ? 'Sichere zuerst das EEPROM. Darin stehen die Kalibrierwerte deines Geräts.'
        : fw == null
            ? 'Wähle rechts eine Firmware oder eine eigene Datei.'
            : Bootloader.verified
                ? 'Bring das Gerät in den Update-Modus und schreibe die Firmware.'
                : 'Schreiben ist freigeschaltet, sobald das Update-Protokoll des Bootloaders bestätigt ist.';
    return PageFrame(title: 'Firmware flashen', children: [
      TwoCols(
        SizedBox(
          height: 420,
          child: FlashDisplay(
            device: s.connected ? 'RA685 ${s.identHex}' : null,
            from: s.connected ? '01.005' : null,
            to: fw == null ? null : (fw.hasStockIdent ? 'Original' : 'N8'),
            fileLabel: fw?.name,
            state: state,
            progress: s.progress,
            codec: s.backupPath == null ? 'fehlt' : p.basename(s.backupPath!),
            codecOk: s.backup != null,
            message: next,
            note: s.status,
            error: s.flashStep == FlashStep.error,
            running: s.busy,
            onQuery: s.busy ? null : s.identify,
            querying: s.busy,
          ),
        ),
        N8Block(
          title: 'Schritte',
          icon: Icons.checklist,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('1. Codeplug und Kalibrierung sichern', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            FilledButton.icon(
                onPressed: s.busy ? null : s.backupNow, icon: const Icon(Icons.save_alt), label: const Text('EEPROM sichern')),
            const SizedBox(height: 14),
            const Text('2. Firmware wählen', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: s.busy
                  ? null
                  : () async {
                      final f = await pickFile('Firmware wählen', ['bin', 'binX', 'binx']);
                      if (f != null) s.setFirmware(f.$1, f.$2);
                    },
              icon: const Icon(Icons.folder_open),
              label: const Text('Datei wählen …'),
            ),
            const SizedBox(height: 14),
            const Text('3. Update-Modus', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            OutlinedButton.icon(
                onPressed: s.busy || s.backup == null ? null : s.enterUpdate,
                icon: const Icon(Icons.system_update_alt),
                label: const Text('Gerät in Update-Modus')),
            const SizedBox(height: 14),
            const Text('4. Schreiben', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            FilledButton.icon(
                onPressed: s.busy || fw == null || s.backup == null || !Bootloader.verified ? null : s.flash,
                icon: const Icon(Icons.bolt),
                label: const Text('Firmware schreiben')),
            const SizedBox(height: 14),
            N8Note(Bootloader.verified ? 'Der Bootloader bleibt immer erhalten.' : Bootloader.why,
                color: n8Warn, icon: Icons.warning_amber),
          ]),
        ),
      ),
      TwoCols(
        N8Block(
          title: 'Datei',
          icon: Icons.description_outlined,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _kv('Name', fw?.name ?? '–'),
            _kv('Größe', fw == null ? '–' : '${fw.size} Byte'),
            _kv('SHA-256', fw?.sha256hex ?? '–'),
            _kv('Format', fw == null ? '–' : (fw.wasBinX ? 'binX (XOR 0x03)' : 'bin (Klartext)')),
            _kv('Prüfung', fw == null ? '–' : (fw.problem ?? 'passt nach 0x08002000')),
          ]),
        ),
        const N8Block(
          title: 'Bereich',
          icon: Icons.memory,
          child: Text('Das Update schreibt nur den Anwendungsbereich ab 0x08002000 (bis 56 KiB). Der Bootloader '
              '(8 KiB ab 0x08000000) bleibt unberührt, der Update-Modus ist also auch nach einem Abbruch wieder erreichbar.'),
        ),
      ),
    ]);
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 110, child: Text(k, style: const TextStyle(color: n8Dim))),
          Expanded(child: SelectableText(v)),
        ]),
      );
}

// ---------------------------------------------------------------- Backups

class BackupPage extends StatelessWidget {
  final AppState s;
  const BackupPage({super.key, required this.s});
  @override
  Widget build(BuildContext context) {
    final files = s.backups;
    return PageFrame(title: 'Sichern & Kalibrierung', children: [
      N8Block(
        title: 'EEPROM-Backups',
        icon: Icons.save_outlined,
        actions: [
          FilledButton.icon(
              onPressed: s.busy ? null : s.backupNow, icon: const Icon(Icons.save_alt), label: const Text('Jetzt sichern')),
        ],
        child: files.isEmpty
            ? const Text('Noch kein Backup. Jedes Lesen vom Gerät legt automatisch eines an.')
            : Column(children: [
                for (final f in files)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.description_outlined, color: n8Blue),
                    title: Text(p.basename(f.path)),
                    subtitle: Text('${f.lengthSync()} Byte'),
                    trailing: TextButton(
                        onPressed: () => s.openImage(p.basename(f.path), f.readAsBytesSync()), child: const Text('Öffnen')),
                  ),
              ]),
      ),
      const N8Note(
          'Die Kalibrierung (ab 0x1D00) ist für jedes Gerät eigen. Die CPS schreibt sie nie zurück; das Backup brauchst '
          'du nur, falls die Firmware sie einmal verliert.'),
    ]);
  }
}

// ---------------------------------------------------------------- Protokoll & Über

class LogPage extends StatelessWidget {
  final AppState s;
  const LogPage({super.key, required this.s});
  @override
  Widget build(BuildContext context) => PageFrame(title: 'Protokoll', children: [
        N8Block(
          title: '${s.log.length} Einträge',
          icon: Icons.receipt_long_outlined,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final l in s.log.reversed)
              Text('${l.at.toIso8601String().substring(11, 19)}  ${l.text}',
                  style: TextStyle(fontFamily: 'monospace', color: l.error ? n8Bad : null)),
          ]),
        ),
      ]);
}

class AboutPage extends StatelessWidget {
  final String version;
  const AboutPage({super.key, required this.version});
  @override
  Widget build(BuildContext context) => PageFrame(title: 'Über', children: [
        N8Block(
          title: 'N8-RA685 $version',
          icon: Icons.info_outline,
          child: const Text('CPS und Firmware-Flasher für das Retevis RA685 im N8-Design. Ein Projekt von Die N8schicht. '
              'Design und Teile des Codes stammen aus der N8-GD-73- und N8-GD-88-App.'),
        ),
      ]);
}

