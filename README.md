# Zentrix Studio

> **A beginner-friendly, cross-platform video editor that lets *anyone*
> build custom effects and transitions.**
>
> Targets: **Windows**, **Linux**, **Android**.

Zentrix Studio is a CapCut / Filmora alternative written in Rust (core
engine) and Flutter (UI). The architecture, tech stack, and phase plan
live in [`CLAUDE.md`](CLAUDE.md) — start there.

---

## Repository layout

```
zentrix_studio/
├── CLAUDE.md                 ← single source of truth for architecture
├── README.md                 ← you are here
├── docs/                     ← detailed design docs and runbooks
│   ├── BOOTSTRAP.md          ← how to bootstrap from a fresh checkout
│   ├── REPO_STRUCTURE.md     ← annotated tree of every package
│   ├── architecture/         ← deeper design documents
│   ├── api/                  ← bridge API spec
│   └── runbooks/             ← per-task operational guides
├── zentrix_core/             ← Rust core engine (cargo workspace member)
│   ├── Cargo.toml
│   ├── src/
│   │   ├── lib.rs            ← crate root, get_engine_info() PoC
│   │   ├── bridge.rs         ← flutter_rust_bridge surface
│   │   ├── bridge/           ← bridge submodules (per domain)
│   │   ├── engine/           ← timeline / playback (stub)
│   │   ├── decoder/          ← FFmpeg (stub)
│   │   ├── renderer/         ← wgpu (stub)
│   │   ├── effects/          ← WGSL + WASM sandbox (stub)
│   │   └── audio/            ← cpal mixer (stub)
│   ├── shaders/              ← WGSL compute shaders
│   └── tests/                ← integration tests (bridge smoke test)
├── zentrix_ui/               ← Flutter app
│   ├── pubspec.yaml
│   ├── lib/main.dart
│   └── lib/src/
│       ├── screens/          ← bridge_po_screen.dart (Phase 1)
│       ├── widgets/          ← editor widgets (Phase 2+)
│       ├── state/            ← Riverpod notifiers
│       ├── models/           ← Dart mirrors of Rust structs (Phase 3+)
│       ├── bridge/           ← generated FFI bindings
│       └── theme/            ← Material 3 themes
└── zentrix_effects/          ← WASM effect plugins (cdylib)
    ├── Cargo.toml
    └── examples/             ← blur, fade, zoom examples
```

## Quick start (after running `docs/BOOTSTRAP.md`)

```bash
# Run the Rust unit tests (proves the PoC function works).
cargo test -p zentrix_core

# Run the Flutter app (requires the codegen step first — see docs).
cd zentrix_ui
flutter_rust_bridge_codegen generate
flutter run -d <device>
```

## Status

**Phase 1 — Architecture & Bootstrap.** Complete. See `CLAUDE.md` §6.

The next phase is **Phase 2 — UI Shell**: timeline, preview pane, media
library, properties panel — all driven by mocked data so the engine
team can iterate on the GPU pipeline in parallel.
