# Retevis RA685 – Hardware

Diese Angaben stammen aus der Analyse der Werks-Firmware `RA685_20210703.binX` (Gerät mit
Version RA685.01.005) und aus dem Auslesen eines Geräts über das Programmierkabel. Daniel hat die
Analyse am 13.12.2026 freigegeben, die vollständige Rückentwicklung am 17.12.2026. Was am Gerät noch nicht nachgemessen ist, steht in der Spalte
**Sicher** als „vermutlich“.

Die Werks-Firmware und die Speicherabbilder liegen bewusst **nicht** im Repository.

## Prozessor

| Was | Wert | Sicher |
|---|---|---|
| MCU | GigaDevice **GD32F3x0** (Cortex-M4, ohne FPU), vermutlich GD32F330C8 (LQFP48, 64 KB Flash, 8 KB RAM) | Familie sicher, Typ vermutlich |
| Erkennungsmerkmale | GPIO bei 0x4800_0000, RCU bei 0x4002_1000, ADC-Takt über `RCU_CFG2` mit IRC28M-Teiler (bei GD32F1x0 und AT32F421 anders), Thumb-2-Befehle | sicher |
| Takt | Werk: HXTAL /2 × 9 über die PLL (0x800cb5c), AHB /1, APB1 und APB2 /2. Bei 16-MHz-Quarz 72 MHz; die Timer-Teiler (TIMER13 720 × 10000 = 10 Hz) passen dazu. Läuft der Quarz nicht an, bleibt es bei IRC8M. Die N8-Firmware nutzt vorerst IRC8M. | Ablauf sicher, Quarz vermutlich 16 MHz |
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
| PA0 | UHF-Empfangszweig ein (**aktiv low**) | sicher |
| PA1 | Taste (Eingang, Pull-up, aktiv low), Tastencode 0, vermutlich PTT | Taste sicher |
| PA2 / PA3 | USART1 TX / RX (Programmierkabel) | sicher |
| PA4 | rote LED (Senden), 0x8007f10 | sicher |
| PA5 | TIMER1_CH0 (AF2), Tonausgabe (Piepser) | vermutlich |
| PA6 | ADC_IN6, Akkuspannung (Abtastzeit 3, Softwarestart, 0x8007760) | sicher |
| PA7 | TIMER2_CH1 (AF1), **Sendeleistung (APC)**, PWM Teiler 21, Periode 256. Tastgrad aus den Abgleichtabellen, außerhalb des Sendens 0. **Nicht** die Beleuchtung. | sicher |
| PA8 | VHF-Sendeendstufe ein (aktiv high) | sicher |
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
| PB7 | Lautsprecherverstärker ein (0x800ae68, mit Nutzerzählung: Ton, Empfang, Radio, Piepser) | sicher |
| PB12 | Schaltausgang, in den UKW-/CTCSS-Abläufen umgeschaltet (0x800680c, 0x8006a58) | Rolle offen |
| PB13 | SCN Funkchip | sicher |
| PB14 | Taste (Eingang, Pull-up), Tastencode 1 | sicher |
| PB15 | Hintergrundbeleuchtung Display (ein/aus, 0x8007e94) | sicher |
| PA15 | VHF-Empfangszweig ein (**aktiv low**) | sicher |
| PC14 | grüne LED (Empfang, Rauschsperre offen), 0x8007ecc | sicher |
| PC15 | Taschenlampe, 0x8007f7c | sicher |
| PF6 | UHF-Sendeendstufe ein (aktiv high) | sicher |
| PF7 | UKW-Rundfunk ein (aktiv low) | sicher |
| PF0, PF1 | als Ausgang eingerichtet, sonst nicht benutzt | sicher |

### HF-Wege (0x8009014, `band` 1 = UHF)

| Zustand | PA0 | PA15 | PF6 | PA8 |
|---|---|---|---|---|
| Aus | high | high | low | low |
| Empfang UHF | **low** | high | – | – |
| Empfang VHF | high | **low** | – | – |
| Senden UHF | – | – | **high** | low |
| Senden VHF | – | – | low | **high** |

„–“ = bleibt wie zuvor.

## Bausteine

| Baustein | Anschluss | Sicher |
|---|---|---|
| Display | **128x64 monochrom**, Controller ST7565/UC1701-Art (132 Spalten RAM, 8 Seiten), bitbang-SPI. Init: `E2 2C 2E 2F 24 81 22 A2 A1 C0 40 AF` | sicher |
| Funkchip | **BK4815** (nicht BK4819), 3-Draht-Bus SCN PB13 / SCK PA10 / SDA PA13. Die 48 Init-Werte sind genau die Vorgaben aus dem BK4815-Datenblatt. | sicher |
| EEPROM | 24C64 (8 KB), I²C 0xA0, 16-Bit-Adresse, SCL PB11 / SDA PA11 | sicher |
| UKW-Radio | **BK1080**: I²C 0x80, Adressbyte `reg << 1 \| RW`, 34 Register aus der Tabelle bei 0x0800dbfc, Kanal = REG0B & 0x3FF + 760 (bzw. + 650 für 65 MHz), STC in REG0A Bit 14 | sicher |
| Schrift-ROM | GB2312 + ASCII 5x7 bei 0x3BFC0, Lesebefehl 0x03 | sicher |

## Funkchip BK4815

**Bus** (0x800346c schreiben, 0x800339c lesen): SCN high, SCK low, SCN low, Adressbyte
`(reg << 1) | RW` (1 = lesen), 16 Datenbits, MSB zuerst, Übernahme mit steigender SCK-Flanke.
Beim Lesen wird PA13 auf Eingang mit Pull-up gestellt und nach jeder fallenden Flanke abgetastet.

**Init** (0x8003b04): REG0C = 0xFFFB, 20 ms, REG0C = 0x0A03, 10 ms, dann die 48 Werte (siehe
`firmware/src/drivers/bk4815.rs`), REG5C = 1, dann 16 Paare AGC-Werte in REG4D (0x80038e0).

**Frequenz** (0x8003704), f in 10-Hz-Schritten: `Wort = f / 40625 · 2^21 · Faktor`,
Bezug 26 MHz / 64. REG71 = obere 16 Bit, REG72 = untere. Davor und danach PLL-Abgleich
(REG0B = 0x0800, 0x8800, 0x9800 mit je 2 ms).

| Band | Bereich | Faktor | REG04 | REG7E | REG7F |
|---|---|---|---|---|---|
| 0 | 361–520 MHz | 1 | B641 | FFF5 | 3568 |
| 1 | 186–270 MHz | 2 | B6C1 | FFEA | 6AD0 |
| 2 | 128–186 MHz | 3 | B7C1 | FFDF | A038 |
| 3 | 270–361 MHz | 1,5 | B741 | FFEF | D01C |

REG7D ist immer 0x76B5. REG01 = 0x8046 bei 25 kHz, 0x0046 bei 12,5 kHz. REG29 Bit 15:10 =
Hubabgleich je Band aus EEPROM 0x1FC0.

**Empfang** (0x80034f0): APC 0, REG70 = A000, Frequenz, REG2B = 4024, REG0C = 0A03, REG6D = 6600,
RX-Verstärkung in REG6C Bit 14:11, REG70 = 0 → A000. Danach Ton-Decoder (0x800448c):
REG42 & 0xD803 plus Ton-Bits, REG74 = 0x8000.

**Senden** (0x8003684): REG28 = 8814, Frequenz, REG11 = 4850, REG2B = 8024, REG0C = F823,
REG6D = E700, REG70 = 0 → E000, Ton-Encoder (0x8004520), dann APC ein.

**Töne**: CTCSS RX in REG5B = `(Modus << 13) | (Ton[0,1 Hz] << 18) / 92330`, CTCSS TX in REG25 =
`(Ton << 17) / 92330`. DCS über REG61 (| 0x800), REG60 (Bit 11:0) und REG5F; Code-Tabelle bei
0x0800dd38. DTMF REG18/REG19, Selektivruf REG22.

**RSSI und Rauschsperre**: RSSI = REG43 Bit 12:0. Öffnen ab RSSI ≥ Öffnungswert, schließen bei
RSSI ≤ Schließwert, Stufe 0 = immer offen:

| Gruppe | Stufe 1 … 9 öffnen | Stufe 1 … 9 schließen |
|---|---|---|
| 0 | 900 800 710 640 580 530 450 400 360 | 780 700 630 560 500 440 380 330 300 |
| 1 | 650 550 500 445 390 340 300 270 240 | 530 450 370 350 310 280 230 215 205 |

## Sendeleistung (APC, 0x8003c34)

PWM-Tastgrad an PA7 (TIMER2_CH1) aus einer 16-Byte-Abgleichtabelle, gewählt nach Leistungsstufe
(0, 1, 2 aus dem Kanal) und Frequenz:

| Frequenz | Index | Stufe 0 | Stufe 1 | Stufe 2 |
|---|---|---|---|---|
| ab 400 MHz | (MHz − 400) / 10 | EEPROM 0x1EC0 | 0x1F40 | 0x1F00 |
| 130–200 MHz | (MHz − 130) / 3, höchstens 15 | 0x1EE0 | 0x1F60 | 0x1F20 |
| 200–260 MHz | (MHz − 200) / 5 | 0x1EF0 | 0x1F70 | 0x1F30 |
| sonst | – | fester Standardwert | | |

Ist EEPROM 0x1F40 leer (0xFF), schreibt die Werks-Firmware beim Start Standardwerte in alle
Abgleichblöcke (0x8008ed8). Die N8-Firmware liest diese Blöcke nur.

## Timer, Interrupts, Schnittstellen

| Was | Wert |
|---|---|
| TIMER13 (IRQ19) | 10-Hz-Takt (Teiler 720, Periode 10000), zählt eine 64-Bit-Zeit aus TIMER1 hoch |
| TIMER1 (IRQ15) | freilaufend, Handler löscht nur das Flag; CH0 an PA5 für den Piepser |
| TIMER2 | APC-PWM an PA7 |
| USART1 (IRQ28) | 9600 8N1 an PA2/PA3, Empfang byteweise an 0x8004ec4 (Klon- und Update-Protokoll) |
| ADC | Kanal 6 (PA6), Akkuspannung |
| SysTick / PendSV / SVC | 0x800afe9 / 0x8008b3d / 0x80099c5 |
| Sendezeitbegrenzung | Einstellung × 150 Takte (vermutlich 100 ms, also × 15 s); in den letzten 10 s blinkt die rote LED |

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
| 0x0000 | Kanäle, je 16 Byte (CHIRP `ga510`-Format) |
| 0x0C00 | Kanalnamen |
| 0x1A00 | Einstellungen, 0x20 Byte |
| 0x1A20 | weitere Einstellungen, 7 Byte |
| 0x1A30 / 0x1A31 | aktueller Kanal A / B |
| 0x1A40, 0x1A60 | je 0x20 Byte (VFO A / B) |
| 0x1A80 | Seitentasten, 4 Byte |
| 0x1BF0 | 0x21 Byte Zusatzeinstellungen |
| 0x1CF0 | Händler-Sperre: 0xCC = nur 144–146 / 430–440 MHz senden |
| 0x1D00–0x1FDF | Abgleich – **nie überschreiben** |
| 0x1EA0 | Update-Merker (0x55 = in den Bootloader) |
| 0x1EC0 … 0x1F70 | Sendeleistung, 9 Tabellen à 16 Byte (siehe APC) |
| 0x1FC0 | Hubabgleich je Band, 8 Byte (Werk: `0C 09 24 1B 05 05 0F 1E`) |
| 0x1FCA | 6 Byte, Bedeutung offen |
| 0x1FD0 | Kennungsblock |

## Einschalt-Kombinationen (laut AR-F5-Unterlagen, am RA685 nicht geprüft)

| Kombination | Wirkung |
|---|---|
| PTT + Seitentaste 2 | Update-Modus (rote LED blinkt) |
| PTT + V/M | „Factory“ (Händler-Sperre) |
| PTT + 5 | „Amateur“ |

## Noch offen

- Flash-Protokoll des Bootloaders (steckt nicht in der App)
- Rolle von PB12, Bedeutung von 0x1FCA
- Menüs und Tastenfunktionen im Einzelnen
