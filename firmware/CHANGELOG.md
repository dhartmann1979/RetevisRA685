# Änderungen

## 0.2.0 – 2026-12-17

- Funkchip ist ein **BK4815**: neuer Treiber `bk4815.rs` mit dem Werks-Busprotokoll
  (`reg << 1 | RW`), der 48er-Init-Tabelle, AGC-Tabelle, Frequenzformel mit den vier Bändern,
  Empfangsablauf, RSSI aus REG43 und der Werks-Rauschsperre. Der alte BK4819-Treiber ist entfernt.
- Pins korrigiert: Beleuchtung ist PB15, PA7 ist die Sende-APC und bleibt jetzt LOW.
- Neu: HF-Wege (PA0/PA15 Empfang, PF6/PA8 Sende-PA), LEDs PA4/PC14, Taschenlampe PC15,
  Lautsprecherverstärker PB7. Die Firmware schaltet beim Empfang den passenden Zweig.
- docs/hardware.md um BK4815, APC-Abgleich, EEPROM-Karte, Timer und Interrupts erweitert.
- Weiterhin kein Senden und keine EEPROM-Schreibzugriffe.

## 0.1.0 – 2026-12-13

- Hardware des RA685 aus der Werks-Firmware RA685.01.005 bestimmt (docs/hardware.md).
- Grundgerüst in Rust: GPIO/RCU für GD32F3x0, Display 128x64, EEPROM 24C64, BK48xx-Bus,
  Tastenfeld, Codeplug im Werksformat.
- N8-Anzeige im Stil der N8-GD-88 mit DualWatch, Einzelanzeige, Startbild und Tastentest.
- Simulator für Bildschirmfotos, `.binX`-Packer (XOR 0x03) für das Retevis-Update-Format.
- Noch nicht am Gerät geprüft; kein Senden, keine EEPROM-Schreibzugriffe.
