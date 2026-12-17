//! Funkchip BK4815 am 3-Draht-Bus: SCN PB13, SCK PA10, SDATA PA13.
//!
//! Alles hier ist aus der Werks-Firmware RA685.01.005 nachvollzogen (Adressen in
//! Klammern) und mit dem BK4815-Datenblatt abgeglichen (die Init-Werte sind genau dessen
//! Vorgaben). PA10/PA13 sind zugleich Tastenzeilen.
//!
//! Bus (0x800346c schreiben, 0x800339c lesen): SCN low, Adressbyte `(reg << 1) | RW`
//! (RW = 1 lesen), dann 16 Datenbits, MSB zuerst, übernommen mit steigender SCK-Flanke.
//!
//! Stand 0.2: Init, Frequenz, Empfang, RSSI und Rauschsperre. Senden ist bewusst nicht
//! eingebaut, solange das Gerät nicht am Messplatz geprüft ist.

use crate::board::{RF_SCK as SCK, RF_SCN as SCN, RF_SDA as SDA};
use crate::hal::delay_us;
use crate::hal::gpio::Pull;

pub const REG_CTRL: u8 = 0x0C;
pub const REG_RSSI: u8 = 0x43;
pub const REG_FREQ_HI: u8 = 0x71;
pub const REG_FREQ_LO: u8 = 0x72;
pub const REG_PWR: u8 = 0x70;

/// Init-Tabelle (Register bei 0x0800dca8, Werte bei 0x0800dcd8, 48 Einträge)
const INIT: [(u8, u16); 48] = [
    (0x01, 0x8046),
    (0x02, 0x0019),
    (0x03, 0x0027),
    (0x04, 0xB641),
    (0x05, 0xF770),
    (0x06, 0xF274),
    (0x07, 0x08F0),
    (0x08, 0xFF33),
    (0x09, 0xC3FA),
    (0x0A, 0xA2A3),
    (0x0B, 0x8800),
    (0x0C, 0x0A03),
    (0x0D, 0x03FD),
    (0x0E, 0x5817),
    (0x0F, 0x9091),
    (0x10, 0x88F9),
    (0x11, 0x5800),
    (0x12, 0x415C),
    (0x13, 0x08A0),
    (0x70, 0xA000),
    (0x28, 0x8814),
    (0x29, 0x4850),
    (0x2C, 0x8A2F),
    (0x2D, 0x1A00),
    (0x41, 0xE000),
    (0x42, 0xD003),
    (0x43, 0x2000),
    (0x44, 0xC000),
    (0x45, 0x44E2),
    (0x47, 0x0A18),
    (0x48, 0xA003),
    (0x49, 0x1A08),
    (0x59, 0xF7A0),
    (0x5A, 0x3CF6),
    (0x5C, 0x4000),
    (0x5D, 0x0048),
    (0x5E, 0x8028),
    (0x62, 0x0003),
    (0x64, 0x0080),
    (0x67, 0xC31F),
    (0x6A, 0xCC31),
    (0x6B, 0x3415),
    (0x6C, 0x5127),
    (0x75, 0x0480),
    (0x7C, 0xF3AC),
    (0x7D, 0x76B5),
    (0x7E, 0xFFF5),
    (0x7F, 0x3568),
];

/// AGC-Tabelle für REG4D (0x80038e0): Index in Bit 15:12, zwei Einträge je Stufe
const AGC_A: [u16; 16] = [
    0x535, 0x4B6, 0x535, 0x5C3, 0x4B6, 0x535, 0x5C3, 0x4B6, 0x535, 0x5C3,
    0x65E, 0x65E, 0x65E, 0x65E, 0x4B6, 0x5C3,
];
const AGC_B: [u16; 16] = [
    0x3AB, 0x2B7, 0x2B7, 0x2B7, 0x300, 0x300, 0x300, 0x352, 0x352, 0x352,
    0x2B7, 0x300, 0x352, 0x3AB, 0x3AB, 0x3AB,
];

/// Bandabhängige Werte (0x8003704): REG04, REG7E, REG7F
const BAND_REG04: [u16; 4] = [0xB641, 0xB6C1, 0xB7C1, 0xB741];
const BAND_REG7E: [u16; 4] = [0xFFF5, 0xFFEA, 0xFFDF, 0xFFEF];
const BAND_REG7F: [u16; 4] = [0x3568, 0x6AD0, 0xA038, 0xD01C];

/// Rauschsperre (0x0800dc58 schließen, 0x0800dc80 öffnen), je Bandgruppe Stufe 0..9,
/// Vergleich mit REG43 Bit 12:0. Stufe 0 = immer offen.
const SQL_CLOSE: [[u16; 10]; 2] = [
    [2000, 780, 700, 630, 560, 500, 440, 380, 330, 300],
    [2000, 530, 450, 370, 350, 310, 280, 230, 215, 205],
];
const SQL_OPEN: [[u16; 10]; 2] = [
    [2000, 900, 800, 710, 640, 580, 530, 450, 400, 360],
    [2000, 650, 550, 500, 445, 390, 340, 300, 270, 240],
];

fn tick() {
    delay_us(1);
}

fn put8(b: u8) {
    for i in (0..8).rev() {
        SDA.set(b >> i & 1 != 0);
        SCK.low();
        tick();
        SCK.high();
        tick();
    }
}

fn start() {
    SDA.output();
    SCN.high();
    SCK.low();
    tick();
    SCN.low();
}

fn stop() {
    SCN.high();
    SCK.high();
    SDA.high();
}

pub fn write(reg: u8, val: u16) {
    start();
    put8(reg << 1);
    put8((val >> 8) as u8);
    put8(val as u8);
    stop();
}

pub fn read(reg: u8) -> u16 {
    start();
    put8(reg << 1 | 1);
    SDA.input(Pull::Up);
    let mut v = 0u16;
    for _ in 0..16 {
        SCK.high();
        tick();
        SCK.low();
        tick();
        v = v << 1 | SDA.is_high() as u16;
    }
    SDA.output();
    stop();
    v
}

fn ms(n: u32) {
    delay_us(n * 1000);
}

/// Grundeinstellung wie 0x8003b04
pub fn init() {
    write(REG_CTRL, 0xFFFB);
    ms(20);
    write(REG_CTRL, 0x0A03);
    ms(10);
    for (r, v) in INIT {
        write(r, v);
    }
    write(0x5C, 0x0001);
    for i in 0..16u16 {
        write(0x4D, AGC_A[i as usize] | 0x0800 | i << 12);
        write(0x4D, AGC_B[i as usize] | i << 12);
    }
}

/// Band der Werks-Firmware: 0 = 361–520 MHz, 1 = 186–270, 2 = 128–186, 3 = 270–361
pub fn band(hz: u32) -> Option<usize> {
    let mhz10k = hz / 10_000;
    match mhz10k {
        36_100..=51_999 => Some(0),
        18_600..=26_999 => Some(1),
        12_800..=18_599 => Some(2),
        27_000..=36_099 => Some(3),
        _ => None,
    }
}

/// PLL neu abgleichen (0x80038a8)
fn pll_cal() {
    write(0x0B, 0x0800);
    ms(2);
    write(0x0B, 0x8800);
    ms(2);
    write(0x0B, 0x9800);
}

/// Frequenz in Hz setzen (0x8003704). Wort = f[10 Hz] / 40625 · 2^21 · Bandfaktor.
pub fn set_frequency(hz: u32) {
    let Some(b) = band(hz) else { return };
    let mut word = ((hz as u64 / 10) << 21) / 40_625;
    word = match b {
        1 => word * 2,
        2 => word * 3,
        3 => word * 3 / 2,
        _ => word,
    };
    pll_cal();
    write(0x04, BAND_REG04[b]);
    write(0x7D, 0x76B5);
    write(0x7E, BAND_REG7E[b]);
    write(0x7F, BAND_REG7F[b]);
    write(REG_FREQ_HI, (word >> 16) as u16);
    write(REG_FREQ_LO, word as u16);
    pll_cal();
}

/// Empfang einschalten (0x80034f0, ohne Ton-Auswertung). `narrow` = 12,5 kHz.
pub fn rx_on(hz: u32, narrow: bool) {
    write(REG_PWR, 0xA000);
    ms(1);
    set_frequency(hz);
    write(0x01, if narrow { 0x0046 } else { 0x8046 });
    write(0x2B, 0x4024);
    write(REG_CTRL, 0x0A03);
    ms(2);
    write(0x6D, 0x6600);
    // RX-PGA (0x8003ce4 mit 5): REG6C Bit 14:11 = 6
    write(0x6C, 0x5127 & !0x7800 | 6 << 11);
    write(REG_PWR, 0x0000);
    ms(2);
    write(REG_PWR, 0xA000);
    ms(1);
    // Kein Ton (0x800448c): CTCSS-Erkennung auf Schlusston 55 Hz, Tondecoder aus
    write(0x5B, 0x261C);
    write(0x5B, ((500u32 << 18) / 92_330) as u16);
    let r42 = read(0x42) & 0xD803 | 0x0100;
    write(0x74, 0x8000);
    write(0x42, r42);
}

/// RSSI-Rohwert (REG43 Bit 12:0), wie ihn die Werks-Rauschsperre vergleicht
pub fn rssi() -> u16 {
    read(REG_RSSI) & 0x1FFF
}

/// Rauschsperre mit Hysterese wie im Werk. `group` 0/1 (Bandgruppe), `level` 0..9.
pub fn squelch(open_now: bool, group: usize, level: usize) -> bool {
    if level == 0 {
        return true;
    }
    let (g, l) = (group.min(1), level.min(9));
    let r = rssi();
    if open_now {
        r > SQL_CLOSE[g][l]
    } else {
        r >= SQL_OPEN[g][l]
    }
}
