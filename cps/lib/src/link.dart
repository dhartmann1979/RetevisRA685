// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Die N8schicht
//
// Die Verbindung zum Funkgerät über das Programmierkabel (USB-Seriell-Wandler im K-Stecker-Kabel). Übernommen aus der
// N8-GD-88-CPS: eine Byte-Leitung mit Empfangspuffer, auf der Codeplug-Protokoll und Flasher arbeiten. Das RA685
// spricht 9600 8N1. Für Tests gibt es eine Leitung ohne Hardware (test/fake_radio.dart).
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_libserialport/flutter_libserialport.dart';

abstract class ByteLink {
  final BytesBuilder _buf = BytesBuilder(copy: true);
  bool lost = false;

  int get length => _buf.length;
  void clear() => _buf.clear();

  /// Die ersten n Bytes aus dem Puffer nehmen
  Uint8List take(int n) {
    final all = _buf.toBytes();
    _buf.clear();
    if (n < all.length) _buf.add(all.sublist(n));
    return Uint8List.sublistView(all, 0, n < all.length ? n : all.length);
  }

  void received(List<int> data) => _buf.add(data);
  Future<void> write(List<int> data);
  Future<void> close();

  /// Wartet, bis n Bytes da sind, und nimmt sie; null nach Ablauf der Zeit
  Future<Uint8List?> read(int n, {int timeoutMs = 1500}) async {
    final end = DateTime.now().add(Duration(milliseconds: timeoutMs));
    while (length < n) {
      if (lost) throw StateError('Verbindung zum Funkgerät verloren');
      if (DateTime.now().isAfter(end)) return null;
      await sleepMs(5);
    }
    return take(n);
  }

  /// Nimmt alles, was bis zur Ruhe (quietMs ohne neue Bytes) oder bis max Bytes ankommt
  Future<Uint8List> drainFor({int quietMs = 150, int max = 256, int timeoutMs = 1000}) async {
    final end = DateTime.now().add(Duration(milliseconds: timeoutMs));
    var last = length;
    var since = DateTime.now();
    while (length < max && DateTime.now().isBefore(end)) {
      await sleepMs(10);
      if (length != last) {
        last = length;
        since = DateTime.now();
      } else if (DateTime.now().difference(since).inMilliseconds >= quietMs) {
        break;
      }
    }
    return take(length);
  }
}

/// Ein serieller Port (Programmierkabel)
class SerialLink extends ByteLink {
  final SerialPort port;
  SerialPortReader? _reader;
  StreamSubscription<Uint8List>? _sub;

  SerialLink._(this.port);

  static List<String> ports() => SerialPort.availablePorts;

  static String describe(String name) {
    try {
      final p = SerialPort(name);
      final d = [p.description, p.manufacturer].whereType<String>().where((s) => s.isNotEmpty).join(' – ');
      p.dispose();
      return d.isEmpty ? name : '$name  ($d)';
    } catch (_) {
      return name;
    }
  }

  static SerialLink open(String name, {int baud = 9600}) {
    final port = SerialPort(name);
    if (!port.openReadWrite()) {
      final e = SerialPort.lastError;
      port.dispose();
      throw StateError('Port $name lässt sich nicht öffnen: ${e?.message ?? 'unbekannter Fehler'}');
    }
    final cfg = SerialPortConfig()
      ..baudRate = baud
      ..bits = 8
      ..parity = SerialPortParity.none
      ..stopBits = 1
      ..setFlowControl(SerialPortFlowControl.none);
    port.config = cfg;
    final link = SerialLink._(port);
    link._reader = SerialPortReader(port);
    link._sub = link._reader!.stream.listen(link.received, onError: (_) => link.lost = true, onDone: () => link.lost = true);
    return link;
  }

  @override
  Future<void> write(List<int> data) async {
    final bytes = Uint8List.fromList(data);
    var off = 0;
    while (off < bytes.length) {
      final n = port.write(Uint8List.sublistView(bytes, off), timeout: 2000);
      if (n <= 0) {
        lost = true;
        throw StateError('Schreiben auf ${port.name} fehlgeschlagen');
      }
      off += n;
    }
    port.drain();
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    _reader?.close();
    if (port.isOpen) port.close();
    port.dispose();
  }
}

Future<void> sleepMs(int ms) => Future.delayed(Duration(milliseconds: ms));

String hex(List<int> b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join(' ');

/// Für Plattformen ohne serielle Ports (und um Platform nicht in jeder Datei zu brauchen)
bool get desktop => Platform.isLinux || Platform.isWindows || Platform.isMacOS;
