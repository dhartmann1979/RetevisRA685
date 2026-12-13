# Änderungen

## 0.1.0 – 2026-12-13

- Hardware des RA685 aus der Werks-Firmware RA685.01.005 bestimmt (docs/hardware.md).
- Grundgerüst in Rust: GPIO/RCU für GD32F3x0, Display 128x64, EEPROM 24C64, BK48xx-Bus,
  Tastenfeld, Codeplug im Werksformat.
- N8-Anzeige im Stil der N8-GD-88 mit DualWatch, Einzelanzeige, Startbild und Tastentest.
- Simulator für Bildschirmfotos, `.binX`-Packer (XOR 0x03) für das Retevis-Update-Format.
- Noch nicht am Gerät geprüft; kein Senden, keine EEPROM-Schreibzugriffe.
