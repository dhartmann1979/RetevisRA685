//! N8-Oberfläche für das 128x64-Display des RA685. Aufbau wie die 128x64-Ansichten der
//! N8-GD-88 (Statuszeile in Negativschrift, Kanalfelder A/B mit Buchstabenkasten, Hinweiszeile),
//! Inhalte wie beim N8-K5Plus (analog, Doppelempfang). Wird unverändert auch im Simulator
//! (sim/) gezeichnet.

pub mod boot;
pub mod home;
pub mod keytest;

use embedded_graphics::mono_font::{ascii, MonoFont, MonoTextStyle};
use embedded_graphics::pixelcolor::BinaryColor;
use embedded_graphics::prelude::*;
use embedded_graphics::primitives::{PrimitiveStyle, Rectangle};
use embedded_graphics::text::{Baseline, Text};

pub const W: usize = 128;
pub const H: usize = 64;

pub const ON: BinaryColor = BinaryColor::On;
pub const OFF: BinaryColor = BinaryColor::Off;

pub const SMALL: &MonoFont = &ascii::FONT_5X8;
pub const MID: &MonoFont = &ascii::FONT_6X10;
pub const BIG: &MonoFont = &ascii::FONT_10X20;

/// Bildspeicher im Seitenformat des Displays: 8 Seiten zu 128 Byte, Bit 0 = oberste Zeile.
pub struct Frame {
    buf: [u8; W * H / 8],
}

impl Frame {
    pub const fn new() -> Self {
        Self { buf: [0; W * H / 8] }
    }

    pub fn clear(&mut self) {
        self.buf = [0; W * H / 8];
    }

    pub fn page(&self, p: usize) -> &[u8] {
        &self.buf[p * W..(p + 1) * W]
    }

    pub fn get(&self, x: usize, y: usize) -> bool {
        self.buf[(y / 8) * W + x] & (1 << (y % 8)) != 0
    }

    #[inline]
    pub fn set(&mut self, x: usize, y: usize, on: bool) {
        if x < W && y < H {
            let b = &mut self.buf[(y / 8) * W + x];
            if on {
                *b |= 1 << (y % 8);
            } else {
                *b &= !(1 << (y % 8));
            }
        }
    }
}

impl Default for Frame {
    fn default() -> Self {
        Self::new()
    }
}

impl OriginDimensions for Frame {
    fn size(&self) -> Size {
        Size::new(W as u32, H as u32)
    }
}

impl DrawTarget for Frame {
    type Color = BinaryColor;
    type Error = core::convert::Infallible;

    fn draw_iter<I: IntoIterator<Item = Pixel<BinaryColor>>>(&mut self, pixels: I) -> Result<(), Self::Error> {
        for Pixel(p, c) in pixels {
            if p.x >= 0 && p.y >= 0 {
                self.set(p.x as usize, p.y as usize, c.is_on());
            }
        }
        Ok(())
    }
}

// --- kleine Zeichenhilfen, überall gleich benutzt ---

pub fn text(f: &mut Frame, font: &MonoFont, x: i32, y: i32, s: &str, c: BinaryColor) -> i32 {
    let style = MonoTextStyle::new(font, c);
    Text::with_baseline(s, Point::new(x, y), style, Baseline::Top).draw(f).ok();
    x + width(font, s)
}

pub fn width(font: &MonoFont, s: &str) -> i32 {
    (font.character_size.width + font.character_spacing) as i32 * s.chars().count() as i32
}

/// Text rechtsbündig bis `right` (exklusiv)
pub fn text_right(f: &mut Frame, font: &MonoFont, right: i32, y: i32, s: &str, c: BinaryColor) {
    text(f, font, right - width(font, s), y, s, c);
}

pub fn fill(f: &mut Frame, x: i32, y: i32, w: u32, h: u32, c: BinaryColor) {
    Rectangle::new(Point::new(x, y), Size::new(w, h)).into_styled(PrimitiveStyle::with_fill(c)).draw(f).ok();
}

pub fn frame_rect(f: &mut Frame, x: i32, y: i32, w: u32, h: u32) {
    Rectangle::new(Point::new(x, y), Size::new(w, h)).into_styled(PrimitiveStyle::with_stroke(ON, 1)).draw(f).ok();
}

pub fn hline(f: &mut Frame, y: i32) {
    fill(f, 0, y, W as u32, 1, ON);
}

/// Negativ-Plakette wie PTT / RX / TX der N8-GD-88; liefert die Breite.
pub fn pill(f: &mut Frame, font: &MonoFont, x: i32, y: i32, s: &str) -> i32 {
    let w = width(font, s) + 3;
    let h = font.character_size.height;
    fill(f, x, y, w as u32, h, ON);
    // Ecken abrunden
    for (cx, cy) in [(x, y), (x + w - 1, y), (x, y + h as i32 - 1), (x + w - 1, y + h as i32 - 1)] {
        fill(f, cx, cy, 1, 1, OFF);
    }
    text(f, font, x + 2, y, s, OFF);
    w
}

/// Akkusymbol 11x6 mit Füllstand
pub fn battery(f: &mut Frame, x: i32, y: i32, pct: u8) {
    frame_rect(f, x, y, 11, 6);
    fill(f, x + 11, y + 2, 1, 2, ON);
    let w = (7 * pct.min(100) as u32 + 50) / 100;
    fill(f, x + 2, y + 2, w, 2, ON);
}

/// Kleine Textpuffer ohne Heap
pub struct TextBuf<const N: usize> {
    buf: [u8; N],
    len: usize,
}

impl<const N: usize> TextBuf<N> {
    pub const fn new() -> Self {
        Self { buf: [0; N], len: 0 }
    }
    pub fn as_str(&self) -> &str {
        core::str::from_utf8(&self.buf[..self.len]).unwrap_or("")
    }
}

impl<const N: usize> Default for TextBuf<N> {
    fn default() -> Self {
        Self::new()
    }
}

impl<const N: usize> core::fmt::Write for TextBuf<N> {
    fn write_str(&mut self, s: &str) -> core::fmt::Result {
        let b = s.as_bytes();
        let n = b.len().min(N - self.len);
        self.buf[self.len..self.len + n].copy_from_slice(&b[..n]);
        self.len += n;
        Ok(())
    }
}
