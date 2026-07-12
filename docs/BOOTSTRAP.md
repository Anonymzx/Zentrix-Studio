# Bootstrap — Zentrix Studio

> **Audience:** a developer cloning the repo for the first time.
> **Goal:** go from `git clone` to `cargo test` + `flutter run` passing.

These commands are **idempotent** — re-running them is safe. The only
state they mutate is your local toolchain install and the new
directories they create.

## 0. Prerequisites

Install on your development machine:

| Tool                | Version    | Why                                      |
|---------------------|------------|------------------------------------------|
| **Rust**            | ≥ 1.75     | `wgpu 22`, `ffmpeg-next 7` need recent. |
| **cargo**           | bundled    | Workspace / crates.                      |
| **Flutter SDK**     | ≥ 3.22     | Dart 3.4+.                               |
| **CMake**           | ≥ 3.18      | Some Rust crates use a C build.          |
| **Android NDK**     | r25+        | Only for Android builds.                 |
| **MSVC Build Tools**| 2022       | Windows-only.                            |

> **Tip:** pin the Rust toolchain with `rustup default 1.79.0` (or
> newer). The repo includes a `rust-toolchain.toml` so this is mostly
> automatic.

## 1. One-time: install the bridge codegen

```bash
cargo install flutter_rust_bridge_codegen --version "^2.0"
```

## 1.5 One-time: install the task runner (optional but recommended)

```bash
cargo install cargo-make
```

After install, common workflows become one-liners:

| Command | What it does |
|---|---|
| `cargo make test` | Run every workspace test |
| `cargo make test-core` | Run only `zentrix_core` tests (proves the PoC) |
| `cargo make lint` | `cargo fmt --check` + `cargo clippy -D warnings` |
| `cargo make frb-generate` | Regenerate Dart FFI bindings |
| `cargo make ci` | Full CI: fmt + clippy + tests + flutter analyze + flutter test |

The `Makefile.toml` is the source of truth for these.

## 2. Initialise the Rust workspace

```bash
# From the repo root.
cd "D:/My Projects/Zentrix Studio"

# (Already done by the bootstrap script — kept here as documentation.)
# cargo new --lib zentrix_core
# cargo new --lib zentrix_effects

# Fetch all workspace dependencies.
cargo fetch

# Build the entire workspace (debug). The default feature set ships
# *no* native media deps, so this should work on a fresh machine.
cargo build

# Run the unit + integration tests.
cargo test --workspace

# Phase 3+ (FFmpeg, wgpu, cpal). Don't run these until the relevant
# modules are implemented — they will require native headers.
#   cargo test -p zentrix_core --features media
#   cargo build -p zentrix_core --features full
```

Expected output: a green "test result: ok" from `zentrix_core`'s
`get_engine_info` test and the bridge smoke test.

## 3. Initialise the Flutter project

```bash
cd "D:/My Projects/Zentrix Studio/zentrix_ui"

# Restore Dart packages.
flutter pub get

# Optional but recommended: enable the lints this repo uses.
dart analyze
```

Expected output: a clean `dart analyze` and the engine-info provider
passing its unit test.

## 4. Generate the FFI bindings

```bash
# Still in zentrix_ui/.
flutter_rust_bridge_codegen generate
```

This regenerates the contents of `zentrix_ui/lib/src/bridge/` from the
Rust source under `zentrix_core/src/bridge.rs`. Re-run it every time
the Rust surface changes.

## 5. Run the PoC on a device

```bash
# Plug in an Android device, or boot an emulator, or run on desktop:
flutter devices               # list available targets
flutter run -d <device-id>    # builds + installs + launches

# Or on Windows desktop, after enabling it:
flutter config --enable-windows-desktop
flutter run -d windows
```

Expected UI: a dark screen with a "Get Engine Info" button. Tap it;
within ~50 ms the string from `zentrix_core::get_engine_info()`
appears.

## 6. Run the Android build (optional)

```bash
flutter build apk --release
```

The NDK will be invoked automatically; first build takes 5–10 minutes.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `error: linking with `link.exe` failed` on Windows | Install "Desktop development with C++" from Visual Studio 2022. |
| `Could not find ffmpeg` | Install FFmpeg dev headers (`brew install ffmpeg` / `apt install libavcodec-dev` / Windows: vcpkg). |
| `flutter_rust_bridge` codegen finds no API | Check that `flutter_rust_bridge.yaml` points at `zentrix_core/src/bridge.rs`. |
| Generated Dart imports `package:flutter_rust_bridge` that fails to resolve | `flutter pub upgrade flutter_rust_bridge`. |
| `wgpu` adapter panic on Linux | Install `vulkan-tools` and `mesa-vulkan-drivers`. |
