<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 Die N8schicht -->
# N8-RA685

CPS und Firmware-Flasher für das **Retevis RA685** im N8-Design, mit **DualWatch**. Ein Projekt von **Die N8schicht**.
Aufbau und Design folgen der N8-GD-73-App, das DualWatch-Konzept der N8-GD-88.

<p align="center">
  <img src="docs/mockups/display_uebersicht.png" width="700" alt="DualWatch-Anzeige der N8-RA685-Firmware (Entwurf)">
</p>

## Stand

| Bereich | Stand |
|---|---|
| Codeplug lesen/schreiben | Fertig für Originalfirmware 01.005: 128 Kanäle mit Namen, Tönen, Ablage. Unbekannte Felder bleiben Byte für Byte erhalten. Geschrieben wird nur 0x0000-0x1C1F |
| Backup | Jedes Lesen sichert das ganze EEPROM (8 KiB) mit Kalibrierung |
| DualWatch | Einstellungen und Live-Vorschau des Displays in der CPS. Gespeichert wird ein 16-Byte-Block für die N8-Firmware, sobald diese seine Adresse festlegt |
| Firmware flashen | Backup, Prüfung der Datei (binX/bin, Vektortabelle, 0x08002000) und Sprung in den Update-Modus fertig. **Schreiben ist gesperrt**, bis das Bootloader-Protokoll am Gerät bestätigt ist |
| Display | 128x64 monochrom, ST7565/UC1701-artiger Controller (aus der Originalfirmware bestätigt) |

## Bauen

```
cd cps
flutter pub get
flutter test
flutter run -d linux        # oder windows / macos
```

## Gerät und Protokoll

- MCU: GD32F3x0 (Cortex-M4, vermutlich GD32F330C8), 64 KiB Flash, 8 KiB RAM. EEPROM 24C64 an I2C. 8 KiB Bootloader ab 0x08000000, App ab 0x08002000.
- Programmierkabel: 9600 8N1. `E`, dann `PROGROMWLTU` (Antwort endet mit 0x06), `F` liefert 8 Byte Kennung.
  Lesen `R addr16 0x40` (Antwort 4 Byte Kopf + 64 Byte), Schreiben `W addr16 0x20` + 32 Byte (ACK 0x06).
- `U` + `UPDATE` setzt EEPROM[0x1EA0] = 0x55 und startet den Bootloader.
- EEPROM: Kanäle 0x0000 (16 Byte, BCD LE in 10 Hz), Namen 0x0C00, Einstellungen 0x1A00, Kalibrierung ab 0x1D00,
  Kennung 0x1FD0. Details: [cps/lib/src/clone.dart](cps/lib/src/clone.dart), [cps/lib/src/codeplug.dart](cps/lib/src/codeplug.dart).

## Firmware

Die N8-Firmware fürs RA685 liegt in [firmware/](firmware/README.md): Rust, aufgebaut nach dem Vorbild
von N8-K5Plus, Anzeige im Stil der N8-GD-88 mit DualWatch. Stand 0.1 ist ein Grundgerüst für die
erste Inbetriebnahme und noch nicht am Gerät geprüft. Die Hardware (Pinbelegung, Bausteine, Tasten,
EEPROM) steht in [docs/hardware.md](docs/hardware.md).

<p align="center">
  <img src="firmware/docs/screenshots/02-dual-bereit.png" width="256" alt="Firmware: DualWatch bereit">
  <img src="firmware/docs/screenshots/03-dual-empfang-b.png" width="256" alt="Firmware: Empfang auf B">
  <img src="firmware/docs/screenshots/04-dual-senden-a.png" width="256" alt="Firmware: Senden auf A">
</p>

## Entwürfe

[docs/mockups](docs/mockups): DualWatch-Bildschirme (128x64), erzeugt mit `render.py` und der 5x7-Schrift der N8-GD-73.
