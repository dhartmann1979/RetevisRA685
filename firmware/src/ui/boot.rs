//! Startbild: N8-Mond, "Die N8schicht", Gerät und Version.

use super::*;

/// N8-Mond (Sichel mit Stern) 16x16, wie das Startlogo der N8-GD-88 im 128x64-Format
const MOON: [u16; 16] = [
    0b0000011111000000,
    0b0001111000000100,
    0b0011100000001110,
    0b0111000000000100,
    0b0110000000000000,
    0b1110000000000000,
    0b1100000000000000,
    0b1100000000000000,
    0b1100000000000000,
    0b1100000000000000,
    0b1110000000000001,
    0b0110000000000011,
    0b0111000000000110,
    0b0011100000001110,
    0b0001111000111100,
    0b0000011111110000,
];

fn moon(f: &mut Frame, x: i32, y: i32) {
    for (r, row) in MOON.iter().enumerate() {
        for c in 0..16 {
            if row >> (15 - c) & 1 != 0 {
                fill(f, x + c * 2, y + r as i32 * 2, 2, 2, ON);
            }
        }
    }
}

pub fn draw(f: &mut Frame, version: &str, callsign: &str) {
    f.clear();
    moon(f, 22, 2);
    text(f, BIG, 60, 8, "N8", ON);
    let t = "Die N8schicht";
    text(f, MID, (W as i32 - width(MID, t)) / 2, 36, t, ON);
    fill(f, 8, 47, 112, 1, ON);
    let mut l = TextBuf::<24>::new();
    let _ = core::fmt::Write::write_fmt(&mut l, format_args!("N8-RA685 {version}"));
    text(f, SMALL, (W as i32 - width(SMALL, l.as_str())) / 2, 49, l.as_str(), ON);
    text(f, SMALL, (W as i32 - width(SMALL, callsign)) / 2, 57, callsign, ON);
}
