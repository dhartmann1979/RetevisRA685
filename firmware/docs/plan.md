# Plan N8-RA685

| # | Schritt | Stand |
|---|---|---|
| 1 | Hardware aus der Werks-Firmware bestimmen (MCU, Pins, Display, Funkchip, EEPROM, Tasten) | ✅ [hardware.md](../../docs/hardware.md) |
| 2 | Grundgerüst: HAL GD32F3x0, Display, EEPROM, BK4815-Bus, Tastenfeld, Codeplug lesen, N8-Anzeige, Simulator | ✅ 0.1 |
| 3 | Flash-Weg klären: Bootloader-Protokoll (Update-Tool, Mitschnitt oder SWD-Dump des Bootloaders) | ⏳ offen |
| 4 | Erste Inbetriebnahme am Gerät: Testbild (Spaltenversatz), Tastentest, EEPROM lesen, RSSI | ⏳ braucht 3 |
| 5 | Takt auf PLL, Hintergrundbeleuchtung per PWM (TIMER2_CH1), Akku (ADC_IN6), Piepser (TIMER1_CH0) | ⏳ |
| 6 | Funkteil: BK4815-Init, Empfang mit Squelch und NF-Weg, CTCSS/DCS, DualWatch-Umschaltung | ⏳ |
| 7 | App-Logik aus N8-K5Plus übernehmen: Menü wie N8-GD-88, Kanäle, VFO, Suchlauf, Betriebsart AFU/Freifunk | ⏳ |
| 8 | Senden (nur nach Freigabe): Leistung aus dem Abgleich ab EEPROM 0x1D00, Sperren nach Betriebsart | ⏳ |
| 9 | UKW-Radio (I²C 0x80), Schrift-ROM für Umlaute | 💡 |

Regeln: Der Werks-Bootloader und der Abgleich im EEPROM (0x1D00–0x1FDF) werden nie überschrieben.
Vor jedem Flashen wird das ganze EEPROM (8 KB) gesichert. Nichts wird ohne Daniels Zustimmung
auf ein Gerät geflasht.
