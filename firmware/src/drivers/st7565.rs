//! Display 128x64 monochrom, Controller ST7565/UC1701-Art (132 Spalten RAM, 8 Seiten),
//! bitbang-SPI wie die Werks-Firmware: MSB zuerst, Daten bei SCK low anlegen, mit SCK high übernehmen.

use crate::board::{LCD_A0, LCD_CS, LCD_SCK, LCD_SDA};
use crate::hal::delay_us;
use crate::ui::Frame;

/// Erste sichtbare Spalte im 132er-RAM. Die Werks-Firmware schreibt ab Spalte 0;
/// ob das Glas bei 0 oder 4 beginnt, wird am Gerät mit dem Testbild geprüft.
pub const COL_OFFSET: u8 = 0;

/// Init-Folge der Werks-Firmware: Reset, Spannungsregler, Kontrast 0x22, Bias 1/9,
/// Spalten gespiegelt (A1), Zeilen normal (C0), Startzeile 0, Anzeige ein.
const INIT: [u8; 12] = [0xE2, 0x2C, 0x2E, 0x2F, 0x24, 0x81, 0x22, 0xA2, 0xA1, 0xC0, 0x40, 0xAF];

fn write(byte: u8, data: bool) {
    LCD_CS.low();
    LCD_A0.set(data);
    for i in (0..8).rev() {
        LCD_SCK.low();
        LCD_SDA.set(byte >> i & 1 != 0);
        LCD_SCK.high();
    }
    LCD_CS.high();
}

fn cmd(c: u8) {
    write(c, false);
}

pub fn init() {
    LCD_SDA.output();
    LCD_SCK.output();
    for (i, &c) in INIT.iter().enumerate() {
        cmd(c);
        // nach Reset und Spannungsstufen etwas warten
        if i < 4 {
            delay_us(5_000);
        }
    }
}

pub fn set_contrast(level: u8) {
    cmd(0x81);
    cmd(level & 0x3F);
}

/// Ganzes Bild übertragen (8 Seiten zu 128 Spalten).
pub fn flush(frame: &Frame) {
    LCD_SDA.output();
    for page in 0..8u8 {
        let col = COL_OFFSET;
        cmd(0xB0 | page);
        cmd(0x10 | (col >> 4));
        cmd(col & 0x0F);
        for &b in frame.page(page as usize) {
            write(b, true);
        }
    }
}
