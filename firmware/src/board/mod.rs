//! Platine des Retevis RA685: Pinbelegung und Grundeinstellung der Pins.
//! Herkunft der Belegung: docs/hardware.md (Analyse der Werks-Firmware RA685.01.005).

pub mod keypad;

use crate::hal::gpio::{Pin, Port, Pull};
use crate::hal::rcu;

/// Grundtakt IRC8M; die Firmware stellt (noch) keine PLL ein.
pub const CPU_MHZ: u32 = 8;

const fn pa(n: u8) -> Pin {
    Pin::new(Port::A, n)
}
const fn pb(n: u8) -> Pin {
    Pin::new(Port::B, n)
}
const fn pc(n: u8) -> Pin {
    Pin::new(Port::C, n)
}
const fn pf(n: u8) -> Pin {
    Pin::new(Port::F, n)
}

// Display (ST7565-Art, bitbang-SPI)
pub const LCD_CS: Pin = pb(10);
pub const LCD_A0: Pin = pb(0);
pub const LCD_SCK: Pin = pa(12);
pub const LCD_SDA: Pin = pa(11);
/// Hintergrundbeleuchtung (Werk: PWM über TIMER2_CH1, hier vorerst nur ein/aus)
pub const BACKLIGHT: Pin = pa(7);

// EEPROM 24C64 (I²C 0xA0)
pub const EE_SCL: Pin = pb(11);
pub const EE_SDA: Pin = pa(11);

// Funkchip BK48xx (3-Draht-Bus)
pub const RF_SCN: Pin = pb(13);
pub const RF_SCK: Pin = pa(10);
pub const RF_SDA: Pin = pa(13);

// UKW-Rundfunkchip (I²C 0x80) und sein Einschalter (aktiv low, vermutlich)
pub const FM_SCL: Pin = pa(10);
pub const FM_SDA: Pin = pa(9);
pub const FM_EN_N: Pin = pf(7);

// Schrift-ROM (GB2312, GT20L16S1Y-Art)
pub const FONT_CS: Pin = pb(9);
pub const FONT_SCK: Pin = pb(8);
pub const FONT_IO: Pin = pc(13);

/// Vermutlich NF-Verstärker (im Empfangsablauf umgeschaltet)
pub const AUDIO_EN: Pin = pb(12);

// Programmierkabel: USART1 an PA2/PA3 (AF1)
pub const UART_TX: Pin = pa(2);
pub const UART_RX: Pin = pa(3);

// Tasten
pub const KEY_PA1: Pin = pa(1);
pub const KEY_PB14: Pin = pb(14);
pub const KEY_ROWS: [Pin; 4] = [pa(12), pa(10), pa(13), pa(14)];
pub const KEY_COLS: [Pin; 4] = [pb(6), pb(5), pb(4), pb(3)];

/// Pins wie die Werks-Firmware einrichten: fast alles Ausgang, Ruhepegel gesetzt.
/// Achtung: PA13/PA14 (SWD) werden dabei GPIO – SWD danach nur mit Connect-under-Reset.
pub fn init() {
    rcu::enable_ahb(rcu::AHB_PA | rcu::AHB_PB | rcu::AHB_PC | rcu::AHB_PF);
    rcu::enable_apb2(rcu::APB2_CFGCMP);

    for n in [0u8, 4, 7, 8, 9, 10, 11, 12, 13, 14, 15] {
        pa(n).output();
    }
    for n in [0u8, 2, 7, 8, 9, 10, 11, 12, 13, 15] {
        pb(n).output();
    }
    for n in [14u8, 15] {
        pc(n).output();
    }
    for n in [0u8, 1, 6, 7] {
        pf(n).output();
    }
    // Ruhepegel wie im Werk (PORTW): PA0, PA15, PB0, PB12, PB13 high
    for p in [pa(0), pa(15), pb(0), pb(12), pb(13)] {
        p.high();
    }
    LCD_CS.high();
    FONT_CS.high();
    FM_EN_N.high();

    // Eingänge
    KEY_PA1.input(Pull::Up);
    KEY_PB14.input(Pull::Up);
    pb(1).input(Pull::None);
    for c in KEY_COLS {
        c.input(Pull::None);
    }
    pa(5).input(Pull::None);

    BACKLIGHT.high();
}
