# Phase 1 — Architecture & Bootstrap

## Goal
Go from an empty repository to a verified Rust ↔ Flutter FFI pipeline,
with no real video logic yet.

## Tasks
1. ✅ Document architecture in `CLAUDE.md`.
2. ✅ Create the monorepo structure.
3. ✅ Capture bootstrap commands in `docs/BOOTSTRAP.md`.
4. ✅ Implement the Hello-World bridge PoC.
5. ✅ Write a Rust unit test for the bridge function.

## Exit criteria
- `cargo test -p zentrix_core` passes.
- `cargo test -p zentrix_effects` passes.
- `dart analyze` is clean in `zentrix_ui/`.
- A Flutter dev running `flutter_rust_bridge_codegen generate && flutter run`
  sees the engine version string in the UI.

## What's deliberately *not* in Phase 1
- No actual video decoding.
- No GPU device or window.
- No project save/load.
- No timeline UI.
- No audio mixing.
- No WASM effect loading.
