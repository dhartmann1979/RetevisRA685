//! N8-RA685: N8-Firmware für das Retevis RA685 (GD32F3x0, BK48xx, 128x64-Display).
//! Stand 0.2: Inbetriebnahme. Startbild, Hauptanzeige mit Doppelempfang aus dem Codeplug,
//! Tastentest. Kein Senden, keine Schreibzugriffe auf das EEPROM.
#![no_std]
#![no_main]
// Grundgerüst: Treiber und Pins sind schon vollständig da, auch wo sie noch keiner nutzt
#![allow(dead_code)]

mod board;
mod codeplug;
mod drivers;
mod hal;
mod ui;

mod version {
    include!(concat!(env!("OUT_DIR"), "/version.rs"));
}

use board::RfPath;
use codeplug::Channel;
use cortex_m_rt::entry;
use drivers::{bk4815, eeprom, st7565};
use ui::home::{Activity, Mode, Pane, State};

static mut FRAME: ui::Frame = ui::Frame::new();

/// Die ersten zwei belegten Kanäle aus dem Codeplug (oder leere, wenn das EEPROM nicht antwortet)
fn load_pair() -> ([Channel; 2], bool) {
    let mut out = [Channel::empty(), Channel::empty()];
    let mut found = 0;
    let mut ok = true;
    for n in 1..=codeplug::CHANNELS as u8 {
        let (mut mem, mut name) = ([0u8; 16], [0u8; 16]);
        ok &= eeprom::read(codeplug::channel_addr(n), &mut mem);
        ok &= eeprom::read(codeplug::name_addr(n), &mut name);
        if !ok {
            break;
        }
        if let Some(ch) = codeplug::parse(n, &mem, &name) {
            out[found] = ch;
            found += 1;
            if found == 2 {
                break;
            }
        }
    }
    (out, ok)
}

#[entry]
fn main() -> ! {
    // Vektortabelle der App (der Werks-Bootloader liegt davor)
    unsafe { (*cortex_m::peripheral::SCB::PTR).vtor.write(0x0800_2000) };

    board::init();
    st7565::init();
    let frame = unsafe { &mut *core::ptr::addr_of_mut!(FRAME) };

    ui::boot::draw(frame, version::VERSION, "Retevis RA685");
    st7565::flush(frame);
    hal::delay_us(1_500_000);

    let (pair, ee_ok) = load_pair();
    bk4815::init();
    let uhf = |hz: u32| hz >= 300_000_000;
    board::rf_path(uhf(pair[0].rx_hz), RfPath::Rx);
    bk4815::rx_on(pair[0].rx_hz, pair[0].narrow);

    let mut keytest = false;
    let mut selected = Pane::A;
    let mut last_key = board::keypad::NONE;
    let mut tick: u32 = 0;
    loop {
        let key = board::keypad::scan();
        if key != last_key && key != board::keypad::NONE {
            match key {
                // Code 19 lange als Umschalter zum Tastentest, bis die Belegung bekannt ist
                19 => keytest = !keytest,
                // vorläufig: jede andere Taste wechselt A/B
                _ => {
                    selected = if selected == Pane::A {
                        Pane::B
                    } else {
                        Pane::A
                    }
                }
            }
        }
        last_key = key;

        // Doppelempfang: abwechselnd auf A und B hören (alle 100 ms)
        tick = tick.wrapping_add(1);
        let listen = if tick / 10 % 2 == 0 {
            &pair[0]
        } else {
            &pair[1]
        };
        if tick % 10 == 0 && listen.rx_hz != 0 {
            board::rf_path(uhf(listen.rx_hz), RfPath::Rx);
            bk4815::set_frequency(listen.rx_hz);
        }

        if keytest {
            ui::keytest::draw(frame, key, bk4815::rssi(), ee_ok);
        } else {
            let st = State {
                a: &pair[0],
                b: &pair[1],
                selected,
                dual: true,
                activity: Activity::Idle,
                mode: Mode::Afu,
                battery_pct: 84,
                seconds: 0,
                squelch: 3,
            };
            ui::home::draw(frame, &st);
        }
        st7565::flush(frame);
        hal::delay_us(10_000);
    }
}

#[panic_handler]
fn panic(_: &core::panic::PanicInfo) -> ! {
    loop {
        cortex_m::asm::nop();
    }
}
