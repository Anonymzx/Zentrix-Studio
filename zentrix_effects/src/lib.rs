//! `zentrix_effects` — user-authored effect plugins compiled to
//! WebAssembly and loaded by the Zentrix core engine via `wasmtime`.
//!
//! An effect is a `cdylib` that exports a small fixed ABI:
//!
//! ```text
//!   effect_manifest() -> JSON   — declares name, parameters, version
//!   effect_apply(input, params) -> output
//! ```
//!
//! The engine imports `zentrix_host_*` functions for texture access,
//! timing, and logging. Sandboxing rules:
//!
//!   - Memory limit: 32 MiB (enforced by wasmtime, not by the module).
//!   - CPU fuel: 10 ms per call (also enforced by the host).
//!   - No filesystem or network imports — the host doesn't provide them.
//!
//! In Phase 1 the module is a stub. The examples in `examples/` are
//! placeholders for Phase 4.

/// Manifest describing a single effect. Serialised to JSON and shown
/// in the UI's "Add Effect" panel.
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct EffectManifest {
    pub id: String,
    pub name: String,
    pub version: String,
    pub parameters: Vec<EffectParameter>,
}

#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct EffectParameter {
    pub name: String,
    pub kind: ParamKind,
    pub default: f32,
    pub min: f32,
    pub max: f32,
}

#[derive(Debug, Clone, Copy, serde::Serialize, serde::Deserialize)]
pub enum ParamKind {
    Slider,
    Toggle,
    Color,
}

/// Default manifest used by the PoC. Replaced per-effect in real
/// plugins. Lives here so the project compiles standalone.
pub fn placeholder_manifest() -> EffectManifest {
    EffectManifest {
        id: "placeholder".into(),
        name: "Placeholder Effect".into(),
        version: "0.1.0".into(),
        parameters: vec![],
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn manifest_round_trips() {
        let m = placeholder_manifest();
        let json = serde_json::to_string(&m).unwrap();
        let back: EffectManifest = serde_json::from_str(&json).unwrap();
        assert_eq!(m.id, back.id);
    }
}
