# Repository Structure — Annotated

This is the *complete* tree with one-line annotations for every entry.
Generated for Phase 1; update whenever a new file lands.

## Top level

| Path                | Purpose                                                       |
|---------------------|---------------------------------------------------------------|
| `CLAUDE.md`         | Architecture, tech stack, phase plan. Single source of truth. |
| `README.md`         | First-stop intro for new contributors.                        |
| `.gitignore`        | Standard Rust + Flutter + FFI artifacts.                      |
| `docs/`             | Design docs, runbooks, API specs.                             |
| `zentrix_core/`     | Rust core engine. The *only* code the UI talks to.            |
| `zentrix_ui/`       | Flutter app. The *only* thing the user sees.                  |
| `zentrix_effects/`  | WASM effect plugins (Rust → wasm32).                          |

## `zentrix_core/`

| Path                       | Purpose                                                              |
|----------------------------|----------------------------------------------------------------------|
| `Cargo.toml`               | Workspace manifest. Pins every dep version.                          |
| `src/lib.rs`               | Crate root. `get_engine_info()` PoC + version const.                 |
| `src/bridge.rs`            | `flutter_rust_bridge` codegen entry point. Re-exports submodules.    |
| `src/bridge/mod.rs`        | Bridge submodules (per domain: project, transport, export, ...).     |
| `src/engine/mod.rs`        | Timeline + playback state machine (stub).                            |
| `src/decoder/mod.rs`       | FFmpeg-backed video/audio decoder (stub).                            |
| `src/renderer/mod.rs`      | wgpu GPU pipeline (stub).                                            |
| `src/effects/mod.rs`       | Built-in WGSL effects + WASM sandbox loader (stub).                  |
| `src/audio/mod.rs`         | cpal-based audio mixer (stub).                                       |
| `shaders/`                 | WGSL source. Embedded at compile time via `include_str!`.            |
| `tests/bridge_smoke.rs`    | Integration test that mirrors the Flutter call site.                 |
| `native/`                  | Per-platform native glue (e.g. JNI for Android).                    |

## `zentrix_ui/`

| Path                                  | Purpose                                            |
|---------------------------------------|----------------------------------------------------|
| `pubspec.yaml`                        | Dart deps. Pins `flutter_rust_bridge` version.     |
| `analysis_options.yaml`               | Lints (flutter_lints baseline + project rules).    |
| `lib/main.dart`                       | App entry. Wraps in `ProviderScope`.               |
| `lib/src/screens/bridge_po_screen.dart` | Phase-1 PoC screen.                              |
| `lib/src/widgets/`                    | Reusable editor widgets (Phase 2+).                |
| `lib/src/state/engine_info_provider.dart` | Riverpod notifier for the PoC.                  |
| `lib/src/models/`                     | Dart mirrors of Rust structs (Phase 3+).           |
| `lib/src/bridge/bridge.dart`          | Hand-written stub until codegen runs.               |
| `lib/src/theme/app_theme.dart`        | Material 3 themes.                                 |
| `test/`                               | `flutter test` suite.                              |

## `zentrix_effects/`

| Path                       | Purpose                                                       |
|----------------------------|---------------------------------------------------------------|
| `Cargo.toml`               | `cdylib` for `wasm32-unknown-unknown` target.                 |
| `src/lib.rs`               | Effect ABI, manifest types, sandbox host imports.             |
| `examples/blur/`           | Placeholder blur effect (Phase 4).                            |
| `examples/fade/`           | Placeholder fade transition (Phase 4).                        |
| `examples/zoom/`           | Placeholder Ken-Burns zoom (Phase 4).                         |
| `wasm/`                    | Built `.wasm` artifacts.                                      |

## `docs/`

| Path                       | Purpose                                                       |
|----------------------------|---------------------------------------------------------------|
| `BOOTSTRAP.md`             | How to install deps and run the PoC.                          |
| `REPO_STRUCTURE.md`        | This file.                                                    |
| `architecture/`            | Deeper design documents (data flow, GPU, audio, ...).         |
| `api/`                     | Bridge API spec per phase.                                    |
| `runbooks/`                | Step-by-step ops guides (release, debug, ...).                |
