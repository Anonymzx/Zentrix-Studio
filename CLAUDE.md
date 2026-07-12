# Zentrix Studio

> A beginner-friendly, cross-platform video editor (CapCut/Filmora alternative)
> with a fully customizable effects engine. Primary targets: **Android** and **Linux**.

---

## 0. Development Environment

> **Read this before running build commands.** The dev host and the
> production targets are different operating systems, and that
> shapes what you can and cannot verify locally.

| | |
|---|---|
| **Host dev OS** | Windows (current machine) |
| **Primary targets** | Android, Linux |
| **Secondary target** | Windows (deferred — same code, same build, no dedicated work) |

### 0.1 Testing strategy

Because the host is Windows, we **cannot** run `flutter run -d linux`
locally — Linux builds are only verifiable on a Linux machine. The
testing split is therefore:

| Target | How to test on this host | What to validate |
|---|---|---|
| **Android** | `flutter run -d android` (emulator or device) | Mobile layout, touch gestures, FFI/JNI bridge, real wgpu/FFmpeg. **Primary mobile target.** |
| **Linux** | Not testable here. Write code to be Linux-compatible from the start (Vulkan wgpu backend, no Windows-only APIs, no DirectX-only paths). | Deferred — only build on a Linux machine. |
| **Windows** (proxy) | `flutter run -d windows` | **Desktop UI layout, responsiveness, mouse/keyboard interactions only.** Not for engine correctness. |

### 0.2 Hard rules

- **Do not** spend time debugging Windows-specific native errors
  (DirectX quirks, MSVC linker issues, Windows-only Vulkan
  extensions). If a Rust / wgpu / FFmpeg problem shows up during a
  Windows build, mark it `// TODO: Fix on Linux target` and move on.
- **Do** keep the code portable. The Rust engine must compile with
  `x86_64-unknown-linux-gnu` and `aarch64-linux-android` from day
  one, even if we only build for `x86_64-pc-windows-msvc` locally.
- **Do** prefer cross-platform Flutter packages and APIs. The
  `window_manager` package is fine on Windows; on Linux it just
  becomes a no-op.
- The Windows build is a **proxy**, not a target. A green Windows
  run does **not** certify a Linux build — it only certifies the
  UI layout, state wiring, and bridge plumbing.

---

## 1. Project Description

**Zentrix Studio** is a next-generation video editor designed around three pillars:

1. **Beginner-friendly** — Clean, intuitive UI with drag-and-drop timeline, smart
   defaults, and a guided experience so first-time users can produce polished
   results in minutes.
2. **Custom Effects Engine** — Anyone can author custom transitions and effects:
   *visually* (parameter knobs in the UI) or *programmatically* (sandboxed
   WebAssembly scripts). The platform ships with built-in WGSL compute effects
   that render on the GPU.
3. **High Performance** — 60 fps timeline playback and 4K export, even on
   mid-range Android devices, thanks to a Rust core and a GPU-first renderer.

---

## 2. Finalized Tech Stack

### 2.1 Core Engine — **Rust** (stable, edition 2021)
| Concern              | Crate                              | Version     | Why                                                |
|----------------------|------------------------------------|-------------|----------------------------------------------------|
| Workspace / Build    | `cargo`                            | ≥ 1.75      | Standard Rust toolchain.                           |
| GPU Rendering        | `wgpu`                             | `22`        | WebGPU impl; Vulkan/Metal/DX12/OpenGL backends.    |
| Video Decode         | `ffmpeg-next`                      | `7`         | Safe Rust bindings to FFmpeg libav*.               |
| Audio                | `cpal`                             | `0.15`      | Low-level cross-platform audio I/O.                |
| Audio Mixing         | `rubato`                           | `0.15`      | Resampling for sample-rate conversion in mixer.    |
| Serialization        | `serde` / `serde_json`             | `1` / `1`   | Project files (`.zentrix`).                        |
| Concurrency          | `tokio` (rt-multi-thread)          | `1`         | Async pipeline between decoder → renderer → UI.    |
| Error Handling       | `thiserror`                        | `1`         | Ergonomic error enums.                             |
| Logging              | `tracing` / `tracing-subscriber`   | `0.1` / `0.3` | Structured logging across modules.              |
| FFI Bridge (gen)     | `flutter_rust_bridge`              | `2`         | Type-safe Dart↔Rust bindings.                      |
| WASM (effect host)   | `wasmtime`                         | `18`        | Sandbox for user-authored effect plugins.          |

### 2.2 UI Layer — **Flutter / Dart** (≥ 3.4)
| Concern              | Package                          | Version  | Why                                |
|----------------------|----------------------------------|----------|------------------------------------|
| State Management     | `flutter_riverpod`               | `^2.5`   | Compile-safe, testable state.      |
| Bridge runtime       | `flutter_rust_bridge`            | `^2.0`   | Generated FFI bindings.            |
| File Picker          | `file_picker`                    | `^8.0`   | Import media.                      |
| Path utilities       | `path_provider`                  | `^2.1`   | Resolve app dirs per platform.     |
| Window control (PC)  | `window_manager`                 | `^0.3`   | Resize/min/max on Windows/Linux.   |
| Project format       | `archive`                        | `^3.4`   | Read/write `.zentrix` zip archive. |

### 2.3 Effect Plugins — **Rust → WebAssembly**
| Concern         | Crate           | Version |
|-----------------|-----------------|---------|
| WASM target     | `wasm32-unknown-unknown` | stable |
| WASM bindings   | `wasm-bindgen`  | `0.2`   |
| Sandbox loader  | `wasmtime`      | `18`    |

### 2.4 Tooling
- **Build orchestrator:** `cargo-make` (`Makefile.toml`)
- **Formatting:** `rustfmt`, `dart format`
- **Linting:** `clippy`, `dart analyze`
- **Testing:** `cargo test`, `flutter test`

---

## 3. Architecture Overview

```
┌──────────────────────────────────────────────────────────────────────┐
│                         UI LAYER (Flutter / Dart)                    │
│  Screens · Widgets · Riverpod State · Project Models                 │
└──────────────────────────────▲───────────────────────────────────────┘
                               │  flutter_rust_bridge (type-safe FFI)
                               │  async streams (frames, progress)
┌──────────────────────────────▼───────────────────────────────────────┐
│                       BRIDGE LAYER (zentrix_core::bridge)            │
│  Dart-callable API surface · Stream handlers · Type marshalling      │
└──────────────────────────────▲───────────────────────────────────────┘
                               │  tokio mpsc channels / Arc<RwLock>
┌──────────────────────────────▼───────────────────────────────────────┐
│                     CORE ENGINE (Rust, async)                        │
│  ┌──────────┐   ┌──────────┐   ┌──────────┐   ┌──────────────────┐    │
│  │ Decoder  │──▶│ Engine   │──▶│ Renderer │──▶│ Effects / WASM   │    │
│  │ (ffmpeg) │   │ Timeline │   │ (wgpu)   │   │ Sandbox          │    │
│  └──────────┘   └──────────┘   └──────────┘   └──────────────────┘    │
│         │                                                 │           │
│         └─────────────── Audio (cpal) ────────────────────┘           │
└──────────────────────────────────────────────────────────────────────┘
                               │  Vulkan / Metal / DX12 / OpenGL
                               ▼
                          GPU (per-platform)
```

### 3.1 Layer Responsibilities
- **UI Layer (Flutter):** Pure presentation. No video logic. Drives the user,
  renders preview frames received from the engine, and calls bridge methods
  for *intent* (load, seek, edit, export).
- **Bridge Layer:** The only API surface UI ever calls. Translates Dart
  types ⇄ Rust types, exposes `Stream<Frame>` for preview, and ensures
  errors propagate as Dart exceptions.
- **Core Engine:** Owns all media state, the GPU device, the timeline model,
  and the render graph. Performs decoding, mixing, and GPU composition.
  Exposes async APIs only — no blocking calls on the bridge.
- **Effect Sandbox:** `wasmtime` instance pool. Untrusted user effects run
  with resource limits (memory, CPU fuel) and *cannot* touch the host
  filesystem or network. Built-in effects bypass WASM and run as WGSL
  compute shaders for native speed.

---

## 4. Data Flow — End-to-End

```
   ┌────────────┐
   │   User     │ taps "Play" in Flutter
   └─────┬──────┘
         │  Riverpod state → bridge.play()
         ▼
   ┌────────────┐
   │ Flutter UI │ (zentrix_ui)
   └─────┬──────┘
         │  flutter_rust_bridge: play(timeline)
         ▼
   ┌────────────┐
   │ Bridge API │ (zentrix_core::bridge)
   └─────┬──────┘
         │  tokio::spawn → engine
         ▼
   ┌────────────────────────────────────────────┐
   │ Rust Engine                                │
   │  ┌──────────┐    ┌──────────────────────┐  │
   │  │ Decoder  │───▶│ Timeline Mixer       │  │
   │  │ (ffmpeg) │    │ (clips + transitions)│  │
   │  └──────────┘    └──────────┬───────────┘  │
   │                             │              │
   │                             ▼              │
   │                    ┌──────────────────────┐│
   │                    │ Renderer (wgpu)      ││
   │                    │  • composite layers  ││
   │                    │  • run effect passes ││
   │                    └──────────┬───────────┘│
   └──────────────────────────────┼────────────┘
                                  │  GPU draw calls
                                  ▼
                          ┌──────────────┐
                          │     GPU      │  (Vulkan/Metal/DX12/GL)
                          └──────┬───────┘
                                 │  rendered frame (BGRA → texture)
                                 ▼
   ┌────────────────────────────────────────────┐
   │ Bridge:    encodes frame → pushes to stream │
   └─────────────────────┬──────────────────────┘
                         │  Stream<Uint8List> (zero-copy via Rust→Dart)
                         ▼
   ┌────────────────────────────────────────────┐
   │ Flutter:  Texture widget displays frame    │
   │           (60 fps)                         │
   └────────────────────────────────────────────┘
```

> **Latency budget:** decode + composite ≤ 8 ms, bridge transfer ≤ 2 ms,
> Flutter paint ≤ 6 ms → 16 ms total per frame at 60 fps.

---

## 5. Repository Layout

See [`docs/REPO_STRUCTURE.md`](docs/REPO_STRUCTURE.md) for the canonical
monorepo tree.

---

## 6. Phase 1 Complete ✅

The following has been delivered in this phase:

- [x] **Architecture** documented (this file).
- [x] **Monorepo skeleton** created with all four top-level packages
      (`zentrix_core`, `zentrix_ui`, `zentrix_effects`, `docs`).
- [x] **Bootstrap commands** captured in
      [`docs/BOOTSTRAP.md`](docs/BOOTSTRAP.md) — copy-paste runnable on a
      fresh machine.
- [x] **Hello-World Bridge PoC** — `get_engine_info()` exposed from Rust
      to Flutter, with a unit test, and a Flutter screen that displays it.

### 6.1 Verification
- `cargo test -p zentrix_core` passes the bridge string test.
  (Heavy media deps are gated behind features, so the default
  build needs no FFmpeg/Vulkan headers — see `Cargo.toml` §features.)
- Flutter app launches and shows the engine version on screen.
- A Rust code change to the version string is reflected in the UI after
  `flutter_rust_bridge_codegen generate` + hot restart.
- `cargo make check` runs `fmt + clippy + test-core` — the minimum
  green pipeline a PR must satisfy.

### 6.2 Known Limitations (deferred to later phases)
- No actual video decoding yet — `decoder/` is a stub.
- No real wgpu device — `renderer/` is a stub.
- No WASM effect loader — `effects/wasm.rs` returns `Unimplemented`.
- No project save/load — `serde` integration is scaffolded only.
- No audio mixing — `audio/` is a stub.

---

## 7. Phase 2 Complete ✅

The visual editor shell is in. Phase 2 deliberately avoids any
video-decoding, project-model, or timeline-logic work; the goal was
to prove the layout, theming, state plumbing, and the second
bridge endpoint (an array, not just a string).

### 7.1 Deliverables

- [x] **Design system** — dark-by-default Material 3 theme with an
      electric-violet accent, surface hierarchy (`editorBackground` →
      `panel` → `track`), `Spacing`/`Radii`/`Surfaces` token classes,
      and a minimal `TextTheme`. See `zentrix_ui/lib/src/theme/app_theme.dart`.
- [x] **Editor shell** — `EditorShellScreen` composes the app bar,
      library panel, preview canvas, and timeline into a single
      `LayoutBuilder`-driven layout that:
      - **Wide (≥ 900 px):** full library column + preview.
      - **Medium (600–899 px):** library collapses to icon rail.
      - **Narrow (< 600 px):** library becomes a hidden drawer opened
        from a hamburger in the app bar.
- [x] **App bar** — brand mark, project name, undo/redo (no-op),
      segmented tool selector (Select / Cut / Text), play/pause
      toggle, prominent `Export` CTA.
- [x] **Left panel** — vertical icon rail (Media / Audio / Text /
      Effects / Transitions) driving the active-tab state via
      `EditorNotifier.selectTab`. Tabs render a placeholder list of
      "asset" rows so the empty state still reads as a feature.
- [x] **Preview canvas** — 16:9 box with custom-painted corner
      brackets, a "Preview Area" placeholder, and a **bridge-sourced
      background colour** (see §7.2).
- [x] **Timeline** — fixed-height panel with a zoom toolbar, a
      `CustomPainter` time ruler, three placeholder track lanes, and
      a static playhead. Horizontal scroll; no clip drag yet.
- [x] **State management** — `EditorNotifier` (`Notifier<EditorState>`)
      with `selectedTool`, `activeTab`, `isPlaying`, `themeMode`.
      All shell widgets read it; mutations go through the intent
      methods so the notifier is the single source of truth.
- [x] **Second bridge endpoint** — `bridge_get_default_canvas_color`
      returning `[u8; 4]`. See §7.2.
- [x] **Tests** — `cargo test -p zentrix_core` exercises the new
      Rust unit + integration tests; `flutter test` exercises the
      editor-state notifier (6 cases).

### 7.2 New bridge endpoint

| Rust                                | Dart                            | Returns          |
|-------------------------------------|---------------------------------|------------------|
| `bridge::bridge_get_default_canvas_color()` | `rustLib.bridgeGetDefaultCanvasColor()` | `Uint8List(4)` (RGBA) |

This is the second of the "prove the bridge can carry more than
strings" tests. The UI reads the four bytes back as `[r, g, b, a]`
and applies them via `Color.fromARGB`. If the bridge call fails or
is still in flight, a hard-coded fallback colour
`Color.fromARGB(255, 30, 30, 30)` keeps the layout stable.

The hand-rolled Dart binding (`zentrix_ui/lib/src/bridge/bridge.dart`)
intentionally returns a `Uint8List` from a hand-coded
`Uint8List.fromList(const [30, 30, 30, 255])` so the UI test surface
is usable before `flutter_rust_bridge_codegen` has been run. The
real generated binding replaces this in the next codegen pass.

### 7.3 Known Limitations (deferred to later phases)

- No actual video frames — preview canvas is a placeholder.
- No project model — there's no `Project`/`Track`/`Clip` data yet.
- Undo/redo, Export, and zoom buttons are wired to no-op
  callbacks; their action handlers land in Phase 3+.
- Drag-to-trim, drop-on-track, and the playhead drag are all
  static; Phase 3 turns them into real gestures.
- No file picker integration yet — the library list is a fixed
  placeholder count (`_kPlaceholderCount = 8`).
- Light theme is a stub; only the dark theme is fully tuned.

---

## 9. Phase 3 Complete ✅

Phase 3 turns the editor shell into a real video app: a
timeline data model, a working decode + render pipeline, a
scrubber, and the first end-to-end bridge call that ships
rendered pixels to the UI. The implementation stays
portable — the default `mock` feature compiles and runs on a
clean clone with zero native dependencies, and the real
FFmpeg / wgpu / audio paths are gated behind `--features
full` for a Linux build host.

### 9.1 Deliverables

- [x] **Timeline model** — `Project { settings, tracks }`,
      `Track { id, name, clips }`, `Clip { id, source_path,
      start_in_source_ms, timeline_start_ms, duration_ms,
      track_id }`. All `Uuid`-keyed, all `serde`-derived, all
      round-trippable through JSON. See
      `zentrix_core/src/engine/timeline.rs`.
- [x] **Video decoder** — `VideoDecoder` trait + `Decoder`
      enum dispatcher. `MockDecoder` is the default (no
      native deps); `FfmpegDecoder` is behind the `media`
      feature. The dispatcher picks FFmpeg first if
      available, otherwise falls back to Mock. See
      `zentrix_core/src/decoder/{mod,mock,ffmpeg}.rs`.
- [x] **GPU renderer** — `Renderer` trait + `RendererKind`
      enum dispatcher. `MockRenderer` tints the decoded
      frame; `WgpuRenderer` is behind the `gpu` feature
      (Phase-3 stub with the real wiring marked
      `// TODO: Fix on Linux target`). The WGSL fullscreen
      shader lives in `zentrix_core/shaders/fullscreen.wgsl`.
- [x] **Playback engine** — `Engine` owns `Project +
      Decoder + RendererKind`. Single hot path:
      `engine.render_at(time_ms) -> RenderedFrame`. See
      `zentrix_core/src/engine/playback.rs`.
- [x] **Bridge transport** — four new FRB endpoints:
      `bridge_open_video`, `bridge_render_frame`,
      `bridge_is_mock`, `bridge_close_video`. The engine is
      a `OnceLock<Mutex<Engine>>` so concurrent Dart
      isolates serialise cleanly. See
      `zentrix_core/src/bridge/transport.rs`.
- [x] **Flutter playback state** —
      `PlaybackNotifier` (`Notifier<PlaybackState>`) with
      `currentTimeMs`, `durationMs`, `isPlaying`, `hasVideo`,
      `isMock`, `currentPath`, `lastFrame`. Distinct from
      `editor_state.dart` on purpose: the scrubber and
      preview surface both want to read & write
      `currentTimeMs` at 30 Hz, and a separate provider
      keeps the rebuild graph tight. See
      `zentrix_ui/lib/src/state/playback_state.dart`.
- [x] **Rendered frame view** — `RenderedFrameView` decodes
      RGBA bytes via `ui.decodeImageFromPixels` (no PNG
      round-trip) and paints via `RawImage`. Falls back to a
      spinner while decoding. Shows a "MOCK" badge when the
      engine is on the procedural path. See
      `zentrix_ui/lib/src/widgets/render_texture.dart`.
- [x] **Scrubber** — Material `Slider` pinned between the
      preview canvas and the timeline. `onChanged` updates
      the visible playhead (no bridge call) and `onChangeEnd`
      triggers a render at the final position. Throttled
      upstream so a fast drag does not fire 60 bridge calls
      per second. See
      `zentrix_ui/lib/src/widgets/scrubber.dart`.
- [x] **Editor shell integration** — `EditorShellScreen`
      mounts the scrubber; `PreviewCanvas` swaps the
      placeholder for `RenderedFrameView` when
      `playback.hasVideo` is true; the app bar's play/pause
      button now drives `playbackProvider` (the
      `editorProvider.isPlaying` flag remains for
      `editor_state_test.dart` compatibility but the
      transport UI is wired to playback).
- [x] **Hand-rolled Dart bridge stub** — `bridge.dart`
      ships `bridgeOpenVideo`, `bridgeRenderFrame`,
      `bridgeIsMock`, `bridgeCloseVideo` so `flutter test`
      and `flutter run -d windows` work without running
      `flutter_rust_bridge_codegen generate`. The stub
      returns a procedural 64×36 frame from the Dart side
      when the native library is not on disk.
- [x] **Tests** — Rust: `cargo test -p zentrix_core` runs
      decoder mock, renderer mock, engine, bridge transport,
      and timeline tests. Dart: `flutter test` runs the
      existing editor-state tests plus the new
      `playback_state_test.dart` (defaults, toggle, close,
      frame equality).

### 9.2 New bridge endpoints

| Rust                                          | Dart                            | Returns          |
|-----------------------------------------------|---------------------------------|------------------|
| `bridge::transport::bridge_open_video(path)`  | `rustLib.bridgeOpenVideo(path:)` | `Future<bool>` (is_mock) |
| `bridge::transport::bridge_render_frame(ms)`  | `rustLib.bridgeRenderFrame(timeMs:)` | `Future<RenderedFrameDto>` |
| `bridge::transport::bridge_is_mock()`         | `rustLib.bridgeIsMock()`        | `bool` (sync)    |
| `bridge::transport::bridge_close_video()`     | `rustLib.bridgeCloseVideo()`    | `Future<void>`   |

`RenderedFrameDto` mirrors the Rust `RenderedFrame`
(`{width, height, ptsMs, rgba: Uint8List}`) one-for-one.
The bytes are RGBA8 row-major, no padding, length =
`width * height * 4`. The Flutter `RenderedFrameView`
decodes them with `ui.decodeImageFromPixels` and paints
the resulting `ui.Image` via `RawImage`.

### 9.3 Texture path

Per the design sign-off in §8, the Phase-3 bridge ships a
`Stream<Uint8List>`-style surface (one `RenderedFrame` per
`bridgeRenderFrame` call), not FRB's `ExternalTexture`. The
rationale — recorded here so the upgrade path is
self-documenting:

- FRB's `ExternalTexture` requires platform-specific
  handle creation (Android `SurfaceTexture`, iOS
  `CVPixelBuffer`, Windows `ID3D11Texture2D`).
- The Android path needs a live `JavaVM` on the Rust
  side; the NDK plumbing is non-trivial and out of
  scope for the Windows-host UI proxy.
- The `// TODO: switch to ExternalTexture on Android once
  NDK + SurfaceTexture plumbing is in place` marker in
  `bridge/transport.rs` and `render_texture.dart`
  documents the upgrade.

### 9.4 Mock path

`mock` is the default feature, not behind a flag. The
default `cargo test -p zentrix_core` build runs the mock
decoder + mock renderer and produces procedural frames the
UI can preview on the Windows host without FFmpeg or
Vulkan. Real impls:

```bash
cargo build -p zentrix_core --features full
```

unlocks `media` (FFmpeg), `gpu` (wgpu), and `audio`
(cpal/rubato). The mock paths stay on so a failure in one
of the native impls falls back gracefully.

### 9.5 Verification

```bash
# Default build — must pass on a clean Windows clone.
cd "D:/My Projects/Zentrix Studio"
cargo test -p zentrix_core

cd zentrix_ui
flutter test
flutter run -d windows   # UI proxy
```

### 9.6 Known Limitations (deferred to later phases)

- **No real frames on Windows** — the UI proxy shows
  procedural mock frames. The FFmpeg / wgpu paths compile
  only on a Linux host with `--features full`.
- **No real playback loop** — `isPlaying` flips the
  state flag; the actual vsync task that ticks
  `bridge_render_frame` at 30 Hz lands in Phase 4.
- **No file picker** — the library list is still
  placeholder. `file_picker` is in `pubspec.yaml` from
  Phase 2 but not yet wired to `playbackProvider.openVideo`.
- **Single video track** — `Project::with_single_video_track`
  is the only project shape; multi-track mixing lands in
  Phase 4 alongside the transitions / effects.
- **No audio** — `audio/` is still a Phase-1 stub.
- **No undo/redo, no export, no properties panel** —
  Phase-2 buttons remain no-op; their handlers land in
  Phase 4.

---

## 10. Next Steps — Phase 4: Timeline Drag & Drop and Multi-Clip Logic

**Goal:** Replace the placeholder timeline with a real
gesture-driven multi-track editor. Drag clips from the
library onto tracks, trim/split with the Cut tool, scrub via
the playhead, and produce a real vsync playback loop
(30 fps tick → `bridge_render_frame`).

Concrete deliverables for Phase 4:
1. **File import wired** — `file_picker` lands in the
   Media tab; on selection, calls
   `playbackProvider.openVideo(path)` and pushes a `Clip`
   onto the active track.
2. **Timeline gestures** — drag clips from the library
   onto tracks; trim handles on the left/right edges of
   each clip; split-at-playhead with the Cut tool;
   playhead drag in the ruler row.
3. **Multi-track mixer** — `Project` gains
   audio/music/text tracks. The renderer composites them
   in z-order. A/V sync via the engine's
   `playback_timestamp`.
4. **Properties panel** — third column for the selected
   clip's parameters (volume, speed, position, in/out).
5. **History** — undo/redo stack. Existing app-bar
   buttons light up.
6. **Export** — the `Export` button writes a `.zentrix`
   archive (zip of `project.json` + `media/`).

Out of scope for Phase 4: real FFmpeg GPU decode (still
behind `--features full` on a Linux host), real wgpu
shader effects (WASM plugin loader), audio mixing UI.

---

*This document is the single source of truth for architecture. Update it
first whenever a foundational decision changes.*
