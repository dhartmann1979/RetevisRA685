//! Codeplug im EEPROM, Aufbau wie bei der Werks-Firmware (und CHIRP, Treiber `ga510`, RA685):
//! 128 Kanäle zu 16 Byte ab 0x0000, Namen zu 16 Byte (10 Zeichen) ab 0x0C00,
//! Einstellungen ab 0x1A00. So bleiben Werks-CPS, CHIRP und N8-CPS austauschbar.

pub const CHANNELS: u16 = 128;
pub const CH_BASE: u16 = 0x0000;
pub const NAME_BASE: u16 = 0x0C00;
pub const SETTINGS_BASE: u16 = 0x1A00;

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Tone {
    None,
    /// CTCSS in 0,1 Hz
    Ctcss(u16),
    /// DCS-Nummer (Index wie CHIRP), invertiert
    Dcs(u16, bool),
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Power {
    High,
    Low,
    Mid,
}

#[derive(Clone, Copy, Debug)]
pub struct Channel {
    pub number: u8,
    pub rx_hz: u32,
    pub tx_hz: u32,
    pub rx_tone: Tone,
    pub tx_tone: Tone,
    pub power: Power,
    pub narrow: bool,
    pub name: [u8; 10],
}

impl Channel {
    pub const fn empty() -> Self {
        Self {
            number: 0,
            rx_hz: 0,
            tx_hz: 0,
            rx_tone: Tone::None,
            tx_tone: Tone::None,
            power: Power::High,
            narrow: false,
            name: [b' '; 10],
        }
    }

    pub fn name(&self) -> &str {
        let n = self.name.iter().position(|&c| c == 0 || c == 0xFF).unwrap_or(10);
        core::str::from_utf8(&self.name[..n]).unwrap_or("").trim_end()
    }

    /// Ablage in Hz (positiv = Sendefrequenz höher)
    pub fn offset(&self) -> i32 {
        self.tx_hz as i32 - self.rx_hz as i32
    }
}

fn lbcd(b: &[u8]) -> Option<u32> {
    let mut v = 0u32;
    for &x in b.iter().rev() {
        let (hi, lo) = (x >> 4, x & 0xF);
        if hi > 9 || lo > 9 {
            return None;
        }
        v = v * 100 + (hi * 10 + lo) as u32;
    }
    Some(v * 10)
}

fn tone(v: u16) -> Tone {
    const DCS_COUNT: u16 = 104;
    match v {
        0 | 0xFFFF => Tone::None,
        1..=669 => {
            let i = v - 1;
            Tone::Dcs(i % DCS_COUNT, i >= DCS_COUNT)
        }
        _ => Tone::Ctcss(v),
    }
}

/// Liest Kanal `number` (1..=128) aus 16 Byte Kanaldaten und 16 Byte Namensfeld.
/// `None`, wenn der Platz leer ist.
pub fn parse(number: u8, mem: &[u8; 16], name: &[u8; 16]) -> Option<Channel> {
    let rx = lbcd(&mem[0..4])?;
    let tx = lbcd(&mem[4..8]).unwrap_or(rx);
    if rx == 0 {
        return None;
    }
    let mut n = [b' '; 10];
    n.copy_from_slice(&name[..10]);
    Some(Channel {
        number,
        rx_hz: rx,
        tx_hz: tx,
        rx_tone: tone(u16::from_le_bytes([mem[8], mem[9]])),
        tx_tone: tone(u16::from_le_bytes([mem[10], mem[11]])),
        power: match mem[14] & 3 {
            1 => Power::Low,
            2 => Power::Mid,
            _ => Power::High,
        },
        narrow: mem[15] & 0x40 != 0,
        name: n,
    })
}

pub fn channel_addr(number: u8) -> u16 {
    CH_BASE + (number as u16 - 1) * 16
}

pub fn name_addr(number: u8) -> u16 {
    NAME_BASE + (number as u16 - 1) * 16
}
