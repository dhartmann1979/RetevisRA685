//! RCU: Takte der Peripherie einschalten.

const RCU: usize = 0x4002_1000;
const AHBEN: usize = RCU + 0x14;
const APB1EN: usize = RCU + 0x1C;
const APB2EN: usize = RCU + 0x18;

pub const AHB_PA: u32 = 1 << 17;
pub const AHB_PB: u32 = 1 << 18;
pub const AHB_PC: u32 = 1 << 19;
pub const AHB_PF: u32 = 1 << 22;
pub const APB1_USART1: u32 = 1 << 17;
pub const APB2_CFGCMP: u32 = 1 << 0;

fn set(reg: usize, bits: u32) {
    unsafe {
        let r = reg as *mut u32;
        r.write_volatile(r.read_volatile() | bits);
    }
}

pub fn enable_ahb(bits: u32) {
    set(AHBEN, bits);
}

pub fn enable_apb1(bits: u32) {
    set(APB1EN, bits);
}

pub fn enable_apb2(bits: u32) {
    set(APB2EN, bits);
}
