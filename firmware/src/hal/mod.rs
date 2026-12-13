//! Kleine HAL für den GD32F3x0 des RA685: nur die Register, die die Firmware braucht,
//! direkt über ihre Adressen (Referenzhandbuch GD32F3x0).

pub mod gpio;
pub mod rcu;

/// Wartet grob `us` Mikrosekunden bei 8 MHz (IRC8M).
#[inline(always)]
pub fn delay_us(us: u32) {
    cortex_m::asm::delay(us.saturating_mul(crate::board::CPU_MHZ));
}
