use std::{env, fs, path::PathBuf};

fn main() {
    let out = PathBuf::from(env::var("OUT_DIR").unwrap());
    fs::copy("memory.x", out.join("memory.x")).unwrap();
    println!("cargo:rustc-link-search={}", out.display());
    println!("cargo:rerun-if-changed=memory.x");
    let ver = env::var("N8_VERSION").unwrap_or_default();
    let ver = if ver.is_empty() { env!("CARGO_PKG_VERSION").to_string() } else { ver.trim_start_matches('v').to_string() };
    fs::write(out.join("version.rs"), format!("pub const VERSION: &str = \"{ver}\";\n")).unwrap();
    println!("cargo:rerun-if-env-changed=N8_VERSION");
}
