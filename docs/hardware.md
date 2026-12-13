# Retevis RA685 – Hardware

Diese Angaben stammen aus der Analyse der Werks-Firmware `RA685_20210703.binX` (Gerät mit
Version RA685.01.005) und aus dem Auslesen eines Geräts über das Programmierkabel. Daniel hat die
Analyse am 13.12.2026 freigegeben. Was am Gerät noch nicht nachgemessen ist, steht in der Spalte
**Sicher** als „vermutlich“.

Die Werks-Firmware und die Speicherabbilder liegen bewusst **nicht** im Repository.

## Prozessor

| Was | Wert | Sicher |
|---|---|---|
| MCU | GigaDevice **GD32F3x0** (Cortex-M4, ohne FPU), vermutlich GD32F330C8 (LQFP48, 64 KB Flash, 8 KB RAM) | Familie sicher, Typ vermutlich |
| Erkennungsmerkmale | GPIO bei 0x4800_0000, RCU bei 0x4002_1000, ADC-Takt über `RCU_CFG2` mit IRC28M-Teiler (bei GD32F1x0 und AT32F421 anders), Thumb-2-Befehle | sicher |
| Takt | IRC8M (8 MHz) als Grundtakt | sicher |
| Flash | 0x0800_0000–0x0800_1FFF Bootloader (8 KB), App ab **0x0800_2000** (max. 56 KB) | sicher |
| RAM | Werks-Firmware nutzt bis 0x2000_1390 (Stack-Spitze) | sicher |
| SWD | **PA13 und PA14 werden nach dem Start als GPIO benutzt** (Funkchip-Daten, Tastenzeilen). SWD geht nur mit „Connect under Reset“ (NRST). | sicher |
| Notweg | Der ROM-Bootloader des GD32 (BOOT0=1, USART0 an PA9/PA10) wäre ein Rettungsweg, falls BOOT0 auf der Platine erreichbar ist | vermutlich |

## Update und Programmierschnittstelle

| Was | Wert |
|---|---|
| Kabel | USART1 an **PA2 (TX) / PA3 (RX)**, AF1, 9600 Baud |
| Codeplug | Protokoll wie CHIRP `ga510.py` (RetevisRA685): `PROGROMWLTU` → 0x06, `F` → 8 Byte Kennung, `R`/`W` in 0x40/0x20-Blöcken, `E` = Ende |
| Kennung | `01 36 01 74 04 00 05 20` (auch im EEPROM bei 0x1FD1) |
| Update-Einstieg | `U` + `UPDATE`: die App schreibt 0x55 an EEPROM 0x1EA0 und springt in den Bootloader |
| Update-Datei | `.binX` = App-Abbild ab 0x0800_2000, jedes Byte XOR 0x03 |
| Bootloader-Protokoll | **noch unbekannt** (steckt im Bootloader, nicht in der App) |

## Pinbelegung

| Pin | Funktion | Sicher |
|---|---|---|
| PA1 | Taste (Eingang, Pull-up, aktiv low), Tastencode 0, vermutlich PTT | Taste sicher |
| PA2 / PA3 | USART1 TX / RX (Programmierkabel) | sicher |
| PA5 | TIMER1_CH0 (AF2), Tonausgabe (Piepser) | vermutlich |
| PA6 | ADC_IN6, Akkuspannung | vermutlich |
| PA7 | TIMER2_CH1 (AF1), PWM für die Hintergrundbeleuchtung | vermutlich |
| PA9 | I²C-SDA zum UKW-Rundfunkchip (Adresse 0x80, BK1080-Art) | sicher |
| PA10 | gemeinsamer Takt: I²C-SCL UKW-Chip, SCK Funkchip, Tastenzeile, Daten Sprachchip | sicher |
| PA11 | gemeinsame Daten: SDA Display, I²C-SDA EEPROM | sicher |
| PA12 | SCK Display, Tastenzeile | sicher |
| PA13 | SDA Funkchip (bidirektional), Tastenzeile (**SWDIO**) | sicher |
| PA14 | Tastenzeile (**SWCLK**) | sicher |
| PB0 | Display A0 (0 = Befehl, 1 = Daten) | sicher |
| PB1 | Eingang, wird vor dem Neustart geprüft (Ladegerät oder Ein-Schalter) | vermutlich |
| PB2 | Takt Sprachausgabe-Chip | vermutlich |
| PB3–PB6 | Tastenspalten (Eingang, aktiv low) | sicher |
| PB8 / PB9 / PC13 | Schrift-ROM (GT20L16S1Y-Art): SCK / CS / Daten | sicher |
| PB10 | Display CS | sicher |
| PB11 | I²C-SCL EEPROM | sicher |
| PB12 | Schaltausgang, im Empfangs-/Sendeablauf umgeschaltet (vermutlich NF-Verstärker) | vermutlich |
| PB13 | SCN Funkchip | sicher |
| PB14 | Taste (Eingang, Pull-up), Tastencode 1 | sicher |
| PF7 | UKW-Rundfunk ein (aktiv low) | vermutlich |
| PA0, PA4, PA8, PA15, PB7, PB15, PC14, PC15, PF0, PF1, PF6 | Ausgänge, Funktion offen (LEDs, PA/LNA, Bandumschaltung, Taschenlampe) | offen |

## Bausteine

| Baustein | Anschluss | Sicher |
|---|---|---|
| Display | **128x64 monochrom**, Controller ST7565/UC1701-Art (132 Spalten RAM, 8 Seiten), bitbang-SPI. Init: `E2 2C 2E 2F 24 81 22 A2 A1 C0 40 AF` | sicher |
| Funkchip | BK48xx (Registerbild wie BK4819), 3-Draht-Bus SCN PB13 / SCK PA10 / SDA PA13 | Familie sicher |
| EEPROM | 24C64 (8 KB), I²C 0xA0, 16-Bit-Adresse, SCL PB11 / SDA PA11 | sicher |
| UKW-Radio | I²C 0x80 an PA9/PA10, 65–108 MHz | vermutlich BK1080 |
| Schrift-ROM | GB2312 + ASCII 5x7 bei 0x3BFC0, Lesebefehl 0x03 | sicher |

## Tastenfeld

Zeilen werden nacheinander auf low gezogen (alle anderen high), Spalten PB6/PB5/PB4/PB3 gelesen.

| Zeile (low) | PB6 | PB5 | PB4 | PB3 |
|---|---|---|---|---|
| keine (Direkttasten) | 4 | 14 | 11 | 8 |
| PA12 | 5 | 15 | 12 | 9 |
| PA10 | 6 | 16 | 13 | 10 |
| PA13 | 7 | 17 | 18 | 19 |
| PA14 | 2 | 3 | – | – |

Die Zahlen sind die Tastencodes der Werks-Firmware. Welche Beschriftung zu welchem Code gehört,
wird am Gerät mit dem Tastentest der N8-Firmware festgestellt.

## EEPROM-Aufteilung (8 KB)

| Bereich | Inhalt |
|---|---|
| 0x0000–0x1C3F | Codeplug (Kanäle, Einstellungen), wie CHIRP |
| 0x1D00–0x1FDF | Abgleich (Sendeleistung, Squelch) – **nie überschreiben** |
| 0x1EA0 | Update-Merker (0x55 = in den Bootloader) |
| 0x1FD0 | Kennungsblock |
