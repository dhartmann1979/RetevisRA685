<h1 align="center">N8-RA685</h1>

<p align="center"><b>N8-Firmware im Design von Die N8schicht für das Retevis RA685</b><br>
Anzeige im Stil der N8-GD-88 (128x64), erweitert um Doppelempfang (DualWatch).
Basis: <a href="https://github.com/dhartmann1979/N8-Baofeng-K5Plus">N8-K5Plus</a> (Rust).</p>

<p align="center">
  <img src="docs/screenshots/02-dual-bereit.png" width="256" alt="DualWatch bereit">
  <img src="docs/screenshots/03-dual-empfang-b.png" width="256" alt="Empfang auf B">
  <img src="docs/screenshots/04-dual-senden-a.png" width="256" alt="Senden auf A">
</p>
<p align="center">
  <img src="docs/screenshots/01-start.png" width="256" alt="Startbild">
  <img src="docs/screenshots/06-dual-freifunk.png" width="256" alt="Freifunk-Modus">
  <img src="docs/screenshots/07-einzel.png" width="256" alt="Ein Kanal groß">
</p>

> **⚠️ Stand 0.1: Inbetriebnahme, noch nicht am Gerät geprüft.** Die Firmware zeigt Startbild,
> Hauptanzeige mit den ersten zwei Kanälen aus dem Codeplug und einen Tastentest. Sie sendet nicht
> und schreibt nichts ins EEPROM. **Noch nicht flashen:** Das Flash-Protokoll des Werks-Bootloaders
> ist noch nicht bekannt, und ein Flash-Vorgang lässt sich nur mit SWD (Connect under Reset)
> sicher rückgängig machen.

## Gerät

Alles zur Hardware (GD32F3x0, BK48xx, ST7565-Display 128x64, EEPROM 24C64, Pinbelegung, Tasten,
Update-Weg) steht in [docs/hardware.md](../docs/hardware.md).

## Bauen

```
cd firmware
tools/build.sh            # build/out/N8-RA685.bin und N8-RA685.binX
tools/make_screenshots.sh # Bildschirmfotos aus dem Simulator nach docs/screenshots/
```

Braucht Rust (stable, Ziel `thumbv7em-none-eabi`, Komponente `llvm-tools`) und Python 3.

## Aufbau

| Ordner | Inhalt |
|---|---|
| `src/hal` | GPIO und Takte des GD32F3x0 |
| `src/board` | Pinbelegung und Tastenfeld des RA685 |
| `src/drivers` | Display (ST7565-Art), EEPROM 24C64, Funkchip BK48xx |
| `src/codeplug.rs` | Codeplug im Werksformat (wie CHIRP, Treiber `ga510`) |
| `src/ui` | N8-Anzeige: Startbild, Hauptanzeige mit DualWatch, Tastentest |
| `sim` | Simulator, zeichnet die Firmware-Bildschirme als PNG |
| `tools` | Bauen, Bildschirmfotos, `.binX`-Packer |

Plan: [docs/plan.md](docs/plan.md). Lizenz: GPL-3.0 (wie N8-K5Plus, siehe [LICENSE](LICENSE)); die CPS im Ordner `cps/` steht unter MIT.
