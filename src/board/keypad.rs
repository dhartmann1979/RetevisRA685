//! Tastenfeld: Zeilen auf low ziehen, Spalten PB6..PB3 lesen (aktiv low).
//! Die Codes entsprechen der Tabelle der Werks-Firmware (docs/hardware.md).

use super::{KEY_COLS, KEY_PA1, KEY_PB14, KEY_ROWS};
use crate::hal::delay_us;

/// Tastencodes je Zeile (erste Zeile: keine Zeile low = Direkttasten) und Spalte.
const MAP: [[u8; 4]; 5] = [
    [4, 14, 11, 8],
    [5, 15, 12, 9],
    [6, 16, 13, 10],
    [7, 17, 18, 19],
    [2, 3, NONE, NONE],
];

pub const NONE: u8 = 0xFF;

/// Liefert den Code der gedrückten Taste oder `NONE`.
/// Die Zeilenpins teilen sich Leitungen mit Funkchip und Display; danach stehen sie wieder high.
pub fn scan() -> u8 {
    if !KEY_PA1.is_high() {
        return 0;
    }
    if !KEY_PB14.is_high() {
        return 1;
    }
    let mut code = NONE;
    'rows: for (r, map) in MAP.iter().enumerate() {
        for row in KEY_ROWS {
            row.high();
        }
        if r > 0 {
            KEY_ROWS[r - 1].low();
        }
        delay_us(5);
        for (c, col) in KEY_COLS.iter().enumerate() {
            if !col.is_high() {
                code = map[c];
                break 'rows;
            }
        }
    }
    for row in KEY_ROWS {
        row.high();
    }
    code
}
