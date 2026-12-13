//! Bindet die Zeichen-Module der Firmware unverändert ein und speichert die Bildschirme
//! als PNG im LCD-Look (graugrün, wie das RA685-Display).

#[path = "../../src/codeplug.rs"]
#[allow(dead_code)]
mod codeplug;
#[path = "../../src/ui/mod.rs"]
#[allow(dead_code)]
mod ui;

use codeplug::{Channel, Power, Tone};
use std::path::Path;
use ui::home::{Activity, Mode, Pane, State};

fn ch(number: u8, name: &str, rx: u32, tx: u32, tone: Tone, power: Power, narrow: bool) -> Channel {
    let mut n = [b' '; 10];
    n[..name.len()].copy_from_slice(name.as_bytes());
    Channel { number, rx_hz: rx, tx_hz: tx, rx_tone: Tone::None, tx_tone: tone, power, narrow, name: n }
}

fn save(f: &ui::Frame, path: &Path, scale: usize) {
    let (w, h) = (ui::W * scale, ui::H * scale);
    let (bg, fg) = ([0xC7u8, 0xCD, 0xB4], [0x19u8, 0x1E, 0x19]);
    let mut data = vec![0u8; w * h * 3];
    for y in 0..h {
        for x in 0..w {
            let c = if f.get(x / scale, y / scale) { fg } else { bg };
            data[(y * w + x) * 3..][..3].copy_from_slice(&c);
        }
    }
    let file = std::fs::File::create(path).expect("PNG anlegen");
    let mut enc = png::Encoder::new(std::io::BufWriter::new(file), w as u32, h as u32);
    enc.set_color(png::ColorType::Rgb);
    enc.set_depth(png::BitDepth::Eight);
    enc.write_header().unwrap().write_image_data(&data).unwrap();
    println!("{}", path.display());
}

fn main() {
    let out = std::env::args().nth(1).unwrap_or_else(|| "docs/screenshots".into());
    let out = Path::new(&out);
    std::fs::create_dir_all(out).unwrap();
    let scale = 4;
    let mut f = ui::Frame::new();

    let relais = ch(1, "DB0XX", 145_600_000, 145_000_000, Tone::Ctcss(670), Power::High, true);
    let pmr = ch(3, "PMR 03", 446_031_250, 446_031_250, Tone::None, Power::Low, true);
    let freenet = ch(17, "Freenet 01", 149_025_000, 149_025_000, Tone::None, Power::Low, true);
    let pmr1 = ch(23, "PMR 01", 446_006_250, 446_006_250, Tone::None, Power::Low, true);

    ui::boot::draw(&mut f, "0.1.0", "Retevis RA685");
    save(&f, &out.join("01-start.png"), scale);

    let base = State {
        a: &relais,
        b: &pmr,
        selected: Pane::A,
        dual: true,
        activity: Activity::Idle,
        mode: Mode::Afu,
        battery_pct: 84,
        seconds: 0,
        squelch: 3,
    };
    ui::home::draw(&mut f, &base);
    save(&f, &out.join("02-dual-bereit.png"), scale);

    ui::home::draw(&mut f, &State { activity: Activity::Rx(Pane::B, 7), seconds: 12, ..base });
    save(&f, &out.join("03-dual-empfang-b.png"), scale);

    ui::home::draw(&mut f, &State { activity: Activity::Tx(Pane::A), seconds: 7, ..base });
    save(&f, &out.join("04-dual-senden-a.png"), scale);

    ui::home::draw(&mut f, &State { selected: Pane::B, ..base });
    save(&f, &out.join("05-dual-b-gewaehlt.png"), scale);

    ui::home::draw(&mut f, &State { a: &freenet, b: &pmr1, mode: Mode::Frei, ..base });
    save(&f, &out.join("06-dual-freifunk.png"), scale);

    ui::home::draw(&mut f, &State { dual: false, ..base });
    save(&f, &out.join("07-einzel.png"), scale);

    ui::home::draw(&mut f, &State { dual: false, activity: Activity::Rx(Pane::A, 11), ..base });
    save(&f, &out.join("08-einzel-empfang.png"), scale);

    ui::keytest::draw(&mut f, 12, 87, true);
    save(&f, &out.join("09-tastentest.png"), scale);
}
