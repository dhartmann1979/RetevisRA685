//! Hauptanzeige. Doppelempfang (DualWatch) wie `home_dual` der N8-GD-88 im 128x64-Format:
//! zwei gleich große Felder A über B, der gewählte Kanal hat den gefüllten Kasten mit Pfeil
//! und die PTT-Plakette; Empfang und Senden zeigen RX/TX am jeweiligen Feld.
//! Ohne Doppelempfang: ein Kanal groß wie `home_fm` der N8-GD-88.

use super::*;
use crate::codeplug::{Channel, Power, Tone};
use core::fmt::Write as _;

#[derive(Clone, Copy, PartialEq, Eq)]
pub enum Pane {
    A,
    B,
}

#[derive(Clone, Copy, PartialEq, Eq)]
pub enum Activity {
    Idle,
    /// Empfang auf einem Feld mit S-Wert 0..=13 (S1..S9, dann +10..+40)
    Rx(Pane, u8),
    Tx(Pane),
}

#[derive(Clone, Copy, PartialEq, Eq)]
pub enum Mode {
    /// Amateurfunk
    Afu,
    /// Freifunk: Senden nur auf PMR446 und Freenet
    Frei,
}

pub struct State<'a> {
    pub a: &'a Channel,
    pub b: &'a Channel,
    pub selected: Pane,
    pub dual: bool,
    pub activity: Activity,
    pub mode: Mode,
    pub battery_pct: u8,
    /// Sekunden des laufenden Empfangs/Sendens
    pub seconds: u16,
    pub squelch: u8,
}

fn freq(buf: &mut TextBuf<16>, hz: u32, decimals: usize) {
    let mhz = hz / 1_000_000;
    let rest = hz % 1_000_000;
    let _ = match decimals {
        3 => write!(buf, "{}.{:03}", mhz, rest / 1000),
        5 => write!(buf, "{}.{:05}", mhz, rest / 10),
        _ => write!(buf, "{}.{:04}", mhz, rest / 100),
    };
}

fn tone(buf: &mut TextBuf<16>, t: Tone) {
    let _ = match t {
        Tone::None => Ok(()),
        Tone::Ctcss(v) => write!(buf, "T{}.{}", v / 10, v % 10),
        Tone::Dcs(i, inv) => write!(buf, "D{:03}{}", i, if inv { 'I' } else { 'N' }),
    };
}

fn power(p: Power) -> &'static str {
    match p {
        Power::High => "5W",
        Power::Mid => "3W",
        Power::Low => "1W",
    }
}

/// Zweite Zeile rechts: Ablage und Ton, sonst Leistung
fn detail(ch: &Channel) -> TextBuf<16> {
    let mut d = TextBuf::<16>::new();
    let off = ch.offset();
    if off != 0 {
        let _ = write!(d, "{}{}.{} ", if off < 0 { '-' } else { '+' }, off.unsigned_abs() / 1_000_000, off.unsigned_abs() % 1_000_000 / 100_000);
    }
    tone(&mut d, ch.tx_tone);
    if d.as_str().is_empty() {
        let _ = write!(d, "{}", power(ch.power));
    }
    d
}

fn smeter(f: &mut Frame, x: i32, y: i32, s: u8) {
    // 13 Segmente: 9 für S1..S9, 4 für +10..+40 (schmaler Abstand davor)
    for i in 0..13u8 {
        let sx = x + i as i32 * 6 + if i >= 9 { 2 } else { 0 };
        if i < s {
            fill(f, sx, y, 5, 5, ON);
        } else {
            frame_rect(f, sx, y, 5, 5);
        }
    }
}

fn status(f: &mut Frame, st: &State) {
    let state = match st.activity {
        Activity::Idle => "RUHE",
        Activity::Rx(..) => "RX",
        Activity::Tx(_) => "TX",
    };
    let x = pill(f, SMALL, 0, 0, state) + 3;
    let mut s = TextBuf::<20>::new();
    let _ = write!(s, "FM {}{}", if st.mode == Mode::Afu { "AFU" } else { "FREI" }, if st.dual { " DUAL" } else { "" });
    text(f, SMALL, x, 0, s.as_str(), ON);
    battery(f, 98, 1, st.battery_pct);
    let mut p = TextBuf::<5>::new();
    let _ = write!(p, "{}%", st.battery_pct.min(99));
    text_right(f, SMALL, 128, 0, p.as_str(), ON);
    hline(f, 8);
}

fn pane(f: &mut Frame, st: &State, which: Pane, y: i32) {
    let ch = if which == Pane::A { st.a } else { st.b };
    let selected = st.selected == which;
    let rx = matches!(st.activity, Activity::Rx(p, _) if p == which);
    let tx = st.activity == Activity::Tx(which);
    let letter = if which == Pane::A { "A" } else { "B" };

    // Buchstabenkasten 9x22: gefüllt beim gewählten oder aktiven Feld
    if selected || rx || tx {
        fill(f, 0, y, 9, 22, ON);
        text(f, MID, 2, y + 1, letter, OFF);
        if selected {
            text(f, SMALL, 2, y + 13, ">", OFF);
        }
    } else {
        frame_rect(f, 0, y, 9, 22);
        text(f, MID, 2, y + 1, letter, ON);
    }

    // Zeile 1: Nummer und Name, rechts die Plakette
    let mut n = TextBuf::<16>::new();
    let _ = write!(n, "{} {}", ch.number, ch.name());
    text(f, MID, 12, y, n.as_str(), ON);
    let tag = if tx {
        Some("TX")
    } else if rx {
        Some("RX")
    } else if selected {
        Some("PTT")
    } else {
        None
    };
    if let Some(t) = tag {
        let w = width(SMALL, t) + 3;
        pill(f, SMALL, 128 - w, y + 1, t);
    }

    // Zeile 2: Frequenz; beim Empfang S-Meter statt der Angaben
    let mut fr = TextBuf::<16>::new();
    let hz = if tx { ch.tx_hz } else { ch.rx_hz };
    freq(&mut fr, hz, 4);
    if let Activity::Rx(p, s) = st.activity {
        if p == which {
            let mut sv = TextBuf::<6>::new();
            let _ = if s <= 9 { write!(sv, "S{}", s.max(1)) } else { write!(sv, "+{}", (s - 9) * 10) };
            text(f, MID, 12, y + 11, sv.as_str(), ON);
            smeter(f, 40, y + 13, s);
            return;
        }
    }
    text(f, MID, 12, y + 11, fr.as_str(), ON);
    let d = if tx { let mut t = TextBuf::<16>::new(); let _ = write!(t, "{}", power(ch.power)); t } else { detail(ch) };
    text_right(f, SMALL, 128, y + 13, d.as_str(), ON);
}

fn hint(f: &mut Frame, st: &State) {
    hline(f, 55);
    let mut h = TextBuf::<26>::new();
    let pane = |p: Pane| if p == Pane::A { 'A' } else { 'B' };
    let _ = match st.activity {
        Activity::Rx(p, _) => write!(h, "Empfang auf {}  {}:{:02}", pane(p), st.seconds / 60, st.seconds % 60),
        Activity::Tx(p) => write!(h, "SENDEN auf {}  {}:{:02}", pane(p), st.seconds / 60, st.seconds % 60),
        Activity::Idle if st.mode == Mode::Frei => write!(h, "Senden nur PMR/Freenet"),
        Activity::Idle => write!(h, "# Optionen   Zur. stopp"),
    };
    text(f, SMALL, 0, 57, h.as_str(), ON);
}

pub fn draw(f: &mut Frame, st: &State) {
    f.clear();
    status(f, st);
    if st.dual {
        pane(f, st, Pane::A, 10);
        hline(f, 32);
        pane(f, st, Pane::B, 33);
        hint(f, st);
    } else {
        single(f, st);
    }
}

/// Ein Kanal groß (wie home_fm der N8-GD-88)
fn single(f: &mut Frame, st: &State) {
    let ch = if st.selected == Pane::A { st.a } else { st.b };
    let mut n = TextBuf::<16>::new();
    let _ = write!(n, "{} {}", ch.number, ch.name());
    text(f, MID, 0, 10, n.as_str(), ON);
    match st.activity {
        Activity::Rx(_, s) => {
            pill(f, SMALL, 112, 11, "RX");
            smeter(f, 0, 46, s);
        }
        Activity::Tx(_) => {
            pill(f, SMALL, 112, 11, "TX");
        }
        Activity::Idle => {}
    }
    let mut fr = TextBuf::<16>::new();
    freq(&mut fr, ch.rx_hz, 3);
    let x = text(f, BIG, 0, 22, fr.as_str(), ON);
    text(f, SMALL, x + 2, 33, "MHz", ON);
    if !matches!(st.activity, Activity::Rx(..)) {
        let d = detail(ch);
        let mut l = TextBuf::<26>::new();
        let _ = write!(l, "{} {} {} SQ{}", d.as_str(), if ch.narrow { "12.5k" } else { "25k" }, power(ch.power), st.squelch);
        text(f, SMALL, 0, 46, l.as_str(), ON);
    }
    hline(f, 55);
    text(f, SMALL, 0, 57, "OK Menue  *Schnell", ON);
}
