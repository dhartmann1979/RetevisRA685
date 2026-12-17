//! Tastentest für die erste Inbetriebnahme: zeigt den Code der gedrückten Taste und den
//! RSSI-Wert des Funkchips. So wird am Gerät die Tastenbelegung festgestellt.

use super::*;
use core::fmt::Write as _;

pub fn draw(f: &mut Frame, key: u8, rssi: u16, ee_ok: bool) {
    f.clear();
    pill(f, SMALL, 0, 0, "TEST");
    text(f, SMALL, 26, 0, "Inbetriebnahme", ON);
    hline(f, 8);
    let mut t = TextBuf::<24>::new();
    let _ = if key == 0xFF { write!(t, "Taste: -") } else { write!(t, "Taste: {key}") };
    text(f, MID, 0, 12, t.as_str(), ON);
    let mut r = TextBuf::<24>::new();
    let _ = write!(r, "RSSI: {rssi}");
    text(f, MID, 0, 24, r.as_str(), ON);
    text(f, MID, 0, 36, if ee_ok { "EEPROM: ok" } else { "EEPROM: Fehler" }, ON);
    hline(f, 55);
    text(f, SMALL, 0, 57, "Spalte 0..131 Rahmen", ON);
    // Rahmen über die volle Breite, um den Spaltenversatz zu prüfen
    frame_rect(f, 0, 9, 128, 46);
}
