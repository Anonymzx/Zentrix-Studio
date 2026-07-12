//! End-to-end tests that exercise the bridge surface.
//!
//! These mirror what the Flutter side will do at runtime: call the
//! bridge function and check the returned string. They act as a
//! safety net so a breaking change to the bridge (e.g. a return-type
//! rename) is caught before the codegen step.

use zentrix_core::bridge::{bridge_get_default_canvas_color, bridge_get_engine_info};
use zentrix_core::{get_default_canvas_color, get_engine_info};

#[test]
fn bridge_and_crate_entry_return_same_value() {
    // The bridge function must return exactly the same string the
    // crate-level helper returns. If they ever diverge, either the
    // bridge is doing post-processing the UI doesn't expect, or
    // somebody changed one and forgot the other.
    assert_eq!(bridge_get_engine_info(), get_engine_info());
}

#[test]
fn bridge_string_is_utf8_safe_for_dart() {
    // flutter_rust_bridge marshals Rust `String` to Dart `String` as
    // UTF-8. We just assert the output is non-empty and printable so
    // the UI test won't choke on a stray null byte.
    let s = bridge_get_engine_info();
    assert!(!s.is_empty());
    assert!(s.chars().all(|c| !c.is_control()));
}

#[test]
fn bridge_canvas_color_matches_crate_helper() {
    // Phase 2 mirror: the bridge must marshal the 4-byte RGBA tuple
    // without reordering or padding. A wrong byte order would render
    // the preview canvas in a different colour on the UI.
    assert_eq!(
        bridge_get_default_canvas_color(),
        get_default_canvas_color(),
    );
}
