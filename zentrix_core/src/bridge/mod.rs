//! `flutter_rust_bridge` API surface.
//!
//! This module is the **only** entry point the Flutter UI is allowed
//! to use. It translates Dart types to Rust types, exposes async
//! functions and `Stream`s, and converts errors into Dart exceptions.
//!
//! Phase 1: a one-line `get_engine_info` PoC.
//! Phase 2: a fixed-size `[u8; 4]` colour tuple.
//! Phase 3: per-frame transport (`bridge_render_frame`,
//! `bridge_open_video`, `bridge_is_mock`, `bridge_close_video`)
//! plus the timeline model re-export.

use crate::{get_default_canvas_color, get_engine_info};

/// Returns a one-line description of the engine.
///
/// Phase-1 PoC endpoint. Calling it from Flutter proves the
/// entire bridge pipeline works: Dart → FFI → Rust → return
/// value marshalling → Dart string → UI rendering.
pub fn bridge_get_engine_info() -> String {
    get_engine_info()
}

/// Returns the default preview-canvas colour as a 4-byte RGBA tuple.
///
/// Phase-2 endpoint. The codegen marshals `[u8; 4]` as a small
/// fixed record on the wire; the UI turns it into a `Color` and
/// applies it to the centre panel.
pub fn bridge_get_default_canvas_color() -> [u8; 4] {
    get_default_canvas_color()
}

// Phase 3 submodules.
pub mod timeline;
pub mod transport;

pub use transport::BridgeError;

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn bridge_returns_engine_info() {
        // Mirror of the test in `lib.rs` but called through
        // the bridge entry point. The codegen will wrap this
        // function in C-FFI; we want the wrapper to be a
        // no-op pass-through.
        let info = bridge_get_engine_info();
        assert!(info.starts_with("Zentrix Studio Engine"));
        assert!(info.contains("wgpu"));
    }

    #[test]
    fn bridge_returns_default_canvas_color() {
        // The bridge must return the *same* tuple as the crate
        // helper. If they ever diverge, either the bridge is
        // doing post-processing the UI doesn't expect, or
        // somebody changed one and forgot the other.
        assert_eq!(
            bridge_get_default_canvas_color(),
            get_default_canvas_color(),
        );
        assert_eq!(bridge_get_default_canvas_color(), [30, 30, 30, 255]);
    }
}
