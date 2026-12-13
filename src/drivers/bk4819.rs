//! Funkchip BK48xx (Registerbild wie BK4819) am 3-Draht-Bus: SCN PB13, SCK PA10, SDA PA13.
//! Ablauf wie bei der Werks-Firmware: SCN low, 8 Bit Registeradresse (Bit 7 = lesen),
//! dann 16 Bit Daten, MSB zuerst. PA10/PA13 sind auch Tastenzeilen.
//!
//! Stand 0.1: Bus und Empfang. Senden ist bewusst noch nicht eingebaut.

use crate::board::{RF_SCK as SCK, RF_SCN as SCN, RF_SDA as SDA};
use crate::hal::delay_us;
use crate::hal::gpio::Pull;

pub const REG_FREQ_LO: u8 = 0x38;
pub const REG_FREQ_HI: u8 = 0x39;
pub const REG_RSSI: u8 = 0x67;
pub const REG_POWER: u8 = 0x30;

fn tick() {
    delay_us(1);
}

fn put8(b: u8) {
    for i in (0..8).rev() {
        SCK.low();
        SDA.set(b >> i & 1 != 0);
        tick();
        SCK.high();
        tick();
    }
}

pub fn write(reg: u8, val: u16) {
    SDA.output();
    SCN.high();
    SCK.low();
    SCN.low();
    put8(reg & 0x7F);
    put8((val >> 8) as u8);
    put8(val as u8);
    SCN.high();
    SCK.high();
    SDA.high();
}

pub fn read(reg: u8) -> u16 {
    SDA.output();
    SCN.high();
    SCK.low();
    SCN.low();
    put8(reg | 0x80);
    SDA.input(Pull::Up);
    let mut v = 0u16;
    for _ in 0..16 {
        SCK.low();
        tick();
        SCK.high();
        tick();
        v = v << 1 | SDA.is_high() as u16;
    }
    SCN.high();
    SDA.output();
    SDA.high();
    SCK.high();
    v
}

/// Frequenz in Hz (Register in 10-Hz-Schritten).
pub fn set_frequency(hz: u32) {
    let f = hz / 10;
    write(REG_FREQ_LO, f as u16);
    write(REG_FREQ_HI, (f >> 16) as u16);
}

/// Empfänger einschalten (Werte aus dem BK4819-Datenblatt, am RA685 noch ungetestet).
pub fn rx_on() {
    write(REG_POWER, 0x0000);
    write(REG_POWER, 0xBFF1);
}

/// RSSI-Rohwert (0,5 dB je Schritt, 160 ≈ -80 dBm laut Datenblatt).
pub fn rssi() -> u16 {
    read(REG_RSSI) & 0x01FF
}
