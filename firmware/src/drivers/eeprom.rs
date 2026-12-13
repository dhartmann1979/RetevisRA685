//! EEPROM 24C64 (8 KB) an I²C 0xA0 mit 16-Bit-Adresse, bitbang wie die Werks-Firmware
//! (SCL PB11, SDA PA11; SDA teilt sich die Leitung mit dem Display).
//! Schreiben ist auf den Codeplug-Bereich begrenzt: Abgleich ab 0x1D00 bleibt unangetastet.

use crate::board::{EE_SCL as SCL, EE_SDA as SDA};
use crate::hal::delay_us;
use crate::hal::gpio::Pull;

const ADDR: u8 = 0xA0;
/// Ende des Bereichs, den die Firmware schreiben darf (wie CHIRP: 0x0000..0x1C1F)
pub const WRITE_LIMIT: u16 = 0x1C20;
pub const SIZE: u16 = 0x2000;

fn d() {
    delay_us(4);
}

fn start() {
    SDA.output();
    SDA.high();
    SCL.high();
    d();
    SDA.low();
    d();
    SCL.low();
}

fn stop() {
    SDA.output();
    SCL.low();
    SDA.low();
    d();
    SCL.high();
    d();
    SDA.high();
    d();
}

/// Ein Byte senden, true = ACK erhalten.
fn put(b: u8) -> bool {
    SDA.output();
    for i in (0..8).rev() {
        SDA.set(b >> i & 1 != 0);
        d();
        SCL.high();
        d();
        SCL.low();
    }
    SDA.input(Pull::Up);
    d();
    SCL.high();
    d();
    let ack = !SDA.is_high();
    SCL.low();
    SDA.output();
    ack
}

fn get(ack: bool) -> u8 {
    SDA.input(Pull::Up);
    let mut b = 0u8;
    for _ in 0..8 {
        d();
        SCL.high();
        d();
        b = b << 1 | SDA.is_high() as u8;
        SCL.low();
    }
    SDA.output();
    SDA.set(!ack);
    d();
    SCL.high();
    d();
    SCL.low();
    b
}

fn address(addr: u16) -> bool {
    start();
    put(ADDR) && put((addr >> 8) as u8) && put(addr as u8)
}

pub fn read(addr: u16, buf: &mut [u8]) -> bool {
    if !address(addr) {
        stop();
        return false;
    }
    start();
    if !put(ADDR | 1) {
        stop();
        return false;
    }
    let n = buf.len();
    for (i, b) in buf.iter_mut().enumerate() {
        *b = get(i + 1 < n);
    }
    stop();
    true
}

/// Schreibt höchstens innerhalb einer 32-Byte-Seite. Alles ab `WRITE_LIMIT` wird abgelehnt.
pub fn write_page(addr: u16, data: &[u8]) -> bool {
    if data.is_empty() || addr as usize + data.len() > WRITE_LIMIT as usize || (addr & 31) as usize + data.len() > 32 {
        return false;
    }
    if !address(addr) {
        stop();
        return false;
    }
    let ok = data.iter().all(|&b| put(b));
    stop();
    delay_us(5_000);
    ok
}
