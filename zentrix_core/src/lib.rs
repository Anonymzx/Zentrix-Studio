//! Zentrix Studio — Core Engine
//!
//! This crate is the heart of Zentrix Studio. It owns all media state,
//! the GPU device, the timeline model, and the render graph. UI code in
//! `zentrix_ui` must NEVER call into this crate directly; it must go
//! through the [`bridge`] module, which is the only public surface.
//!
//! High-level layout:
//!
//! ```text
//!   ┌─────────────┐    ┌─────────────┐    ┌─────────────┐
//!   │  decoder/   │───▶│   engine/   │───▶│  renderer/  │
//!   │  (ffmpeg)   │    │  (timeline) │    │   (wgpu)    │
//!   └─────────────┘    └─────────────┘    └─────────────┘
//!          │                  │                  │
//!          └────── audio/ ────┴──── effects/ ────┘
//!                          │
//!                       bridge/   ← flutter_rust_bridge API surface
//! ```
//!
//! See `docs/architecture/` for the full design documents.

#![deny(rust_2018_idioms)]
#![warn(missing_debug_implementations)]
#![warn(unreachable_pub)]

// Public modules — these are the only ones the bridge is allowed to use.
pub mod audio;
pub mod bridge;
pub mod decoder;
pub mod effects;
pub mod engine;
pub mod renderer;

// Re-export the version string so the bridge and tests have a single
// source of truth for "what engine are we running?".
/// The semantic version of the Zentrix core engine. Bumped in `Cargo.toml`
/// via `cargo release`; kept here as a `const` so non-Cargo callers
/// (e.g. generated bridge code) can reference it without parsing TOML.
pub const ENGINE_VERSION: &str = env!("CARGO_PKG_VERSION");

/// Human-readable engine banner. Used by the PoC bridge call and by the
/// startup log line.
pub const ENGINE_BANNER: &str = "Zentrix Studio Engine";

/// Default background colour for the preview canvas, in 0-255 RGBA.
///
/// Returned to the UI via the bridge; the Flutter side applies it to
/// the centre panel so we can tune the "empty stage" colour from Rust
/// without a UI redeploy.
pub const DEFAULT_CANVAS_COLOR: [u8; 4] = [30, 30, 30, 255];

/// Returns a one-line description of the engine. This is the **only**
/// function the UI needs to call in Phase 1 to prove the bridge works.
///
/// In later phases this will return a richer struct (capabilities,
/// supported codecs, GPU adapter info, etc.).
pub fn get_engine_info() -> String {
    format!(
        "{} v{} - Powered by Rust + wgpu",
        ENGINE_BANNER, ENGINE_VERSION
    )
}

/// Returns the default preview-canvas colour as a 4-byte RGBA tuple.
///
/// This is the Phase-2 "complex data" bridge call: it proves the FFI
/// pipeline can marshal fixed-size arrays, not just strings. The UI
/// applies the colour to the centre preview panel.
pub fn get_default_canvas_color() -> [u8; 4] {
    DEFAULT_CANVAS_COLOR
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn engine_version_is_non_empty() {
        // Sanity: a forgotten bump in Cargo.toml should fail CI loudly.
        assert!(!ENGINE_VERSION.is_empty(), "ENGINE_VERSION must be set");
        assert!(
            ENGINE_VERSION.contains('.'),
            "ENGINE_VERSION must be semver-shaped, got {:?}",
            ENGINE_VERSION
        );
    }

    #[test]
    fn banner_is_stable() {
        // UI code may match on this string; changing it is a breaking
        // change for downstream consumers.
        assert_eq!(ENGINE_BANNER, "Zentrix Studio Engine");
    }

    #[test]
    fn get_engine_info_contains_expected_tokens() {
        // The Phase-1 PoC test: the bridge string must be non-empty and
        // advertise both Rust and wgpu, so the UI can show the tech
        // stack in the about screen.
        let info = get_engine_info();
        assert!(info.contains("Zentrix Studio Engine"));
        assert!(info.contains(ENGINE_VERSION));
        assert!(info.contains("Rust"));
        assert!(info.contains("wgpu"));
    }
}
