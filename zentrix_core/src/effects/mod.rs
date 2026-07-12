//! Built-in effects (WGSL compute shaders) plus the WASM sandbox loader
//! for user-authored effect plugins.
//!
//! Two execution paths live in this module:
//!
//! 1. **Built-in effects** — written in WGSL, compiled at build time
//!    via `include_str!` and dispatched as wgpu compute passes for
//!    native speed. Examples: blur, fade, zoom, colour grading.
//!
//! 2. **Custom effects** — users author effects in Rust (compiled to
//!    `wasm32-unknown-unknown`) or any WASM-capable language. The
//!    `wasmtime` engine loads them in a sandbox with strict resource
//!    limits (memory, fuel, no host I/O).
//!
//! In Phase 1 this module is a stub.

use thiserror::Error;

#[derive(Debug, Error)]
pub enum EffectError {
    #[error("effect loader not yet implemented (Phase 1 stub)")]
    Unimplemented,
}

/// Identifier for a built-in effect.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum BuiltinEffect {
    Blur,
    Fade,
    Zoom,
}

/// Load a user-authored effect from a `.wasm` file. Phase 1: stub.
pub fn load_wasm_effect(_path: &str) -> Result<(), EffectError> {
    // TODO(phase-4): compile wasmtime module, instantiate with host
    // TODO(phase-4): imports for texture handles, run with fuel limit.
    Err(EffectError::Unimplemented)
}
