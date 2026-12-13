//! GPIO des GD32F3x0 (gleiche Lage wie STM32F0: Ports ab 0x4800_0000).

#[derive(Clone, Copy, PartialEq, Eq)]
#[repr(usize)]
pub enum Port {
    A = 0x4800_0000,
    B = 0x4800_0400,
    C = 0x4800_0800,
    F = 0x4800_1400,
}

const CTL: usize = 0x00;
const OMODE: usize = 0x04;
const OSPD: usize = 0x08;
const PUD: usize = 0x0C;
const ISTAT: usize = 0x10;
const BOP: usize = 0x18;
const AFSEL0: usize = 0x20;
const BC: usize = 0x28;

#[derive(Clone, Copy, PartialEq, Eq)]
pub enum Mode {
    Input = 0,
    Output = 1,
    Alt = 2,
    Analog = 3,
}

#[derive(Clone, Copy, PartialEq, Eq)]
pub enum Pull {
    None = 0,
    Up = 1,
    Down = 2,
}

/// Ein Pin: Port und Nummer.
#[derive(Clone, Copy, PartialEq, Eq)]
pub struct Pin {
    pub port: Port,
    pub n: u8,
}

impl Pin {
    pub const fn new(port: Port, n: u8) -> Self {
        Self { port, n }
    }

    #[inline(always)]
    fn reg(self, off: usize) -> *mut u32 {
        (self.port as usize + off) as *mut u32
    }

    fn modify(self, off: usize, width: u32, val: u32) {
        let shift = self.n as u32 * width;
        let mask = ((1u32 << width) - 1) << shift;
        unsafe {
            let r = self.reg(off);
            r.write_volatile((r.read_volatile() & !mask) | ((val << shift) & mask));
        }
    }

    pub fn mode(self, mode: Mode, pull: Pull) {
        self.modify(PUD, 2, pull as u32);
        self.modify(CTL, 2, mode as u32);
    }

    /// Gegentakt, höchste Geschwindigkeit (wie die Werks-Firmware).
    pub fn output(self) {
        self.modify(OMODE, 1, 0);
        self.modify(OSPD, 2, 3);
        self.mode(Mode::Output, Pull::None);
    }

    pub fn input(self, pull: Pull) {
        self.mode(Mode::Input, pull);
    }

    pub fn alt(self, af: u8, pull: Pull) {
        let (off, idx) = if self.n < 8 { (AFSEL0, self.n) } else { (AFSEL0 + 4, self.n - 8) };
        let shift = idx as u32 * 4;
        unsafe {
            let r = self.reg(off);
            r.write_volatile((r.read_volatile() & !(0xF << shift)) | ((af as u32 & 0xF) << shift));
        }
        self.modify(OMODE, 1, 0);
        self.modify(OSPD, 2, 3);
        self.mode(Mode::Alt, pull);
    }

    #[inline(always)]
    pub fn high(self) {
        unsafe { self.reg(BOP).write_volatile(1 << self.n) }
    }

    #[inline(always)]
    pub fn low(self) {
        unsafe { self.reg(BC).write_volatile(1 << self.n) }
    }

    #[inline(always)]
    pub fn set(self, on: bool) {
        if on {
            self.high()
        } else {
            self.low()
        }
    }

    #[inline(always)]
    pub fn is_high(self) -> bool {
        unsafe { self.reg(ISTAT).read_volatile() & (1 << self.n) != 0 }
    }
}

/// Alle Eingänge eines Ports auf einmal.
pub fn read_port(port: Port) -> u16 {
    unsafe { ((port as usize + ISTAT) as *const u32).read_volatile() as u16 }
}
