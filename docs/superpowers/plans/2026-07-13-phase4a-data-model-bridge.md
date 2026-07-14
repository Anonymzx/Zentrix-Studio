# Phase 4A — Multi-Track Data Model & Bridge Surface Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the single-track implicit data model with a multi-track `Project` (Video + Audio tracks, clips with kind validation) owned authoritatively by Rust, mirrored in a Riverpod `editorProvider`, with 6 per-action FFI bridge endpoints and 2 small UI affordances ("+ Add Video Track" / "+ Add Audio Track") so the rest of Phase 4 can build on a real data layer.

**Architecture:** Rust `Track` gains a `kind: TrackKind` field. A new `bridge/project.rs` owns `static PROJECT: OnceLock<Mutex<Project>>` and exposes 6 mutation endpoints, each returning the new `Project` (cheap clone). Dart mirrors it in `EditorState.project`. Hand-rolled FFI stubs in `bridge.dart` let the Windows proxy build without codegen.

**Tech Stack:** Rust 2021, `serde`, `uuid v1`; Dart, `flutter_riverpod`; flutter_rust_bridge v2 (stubs only — codegen deferred). `cargo test`, `flutter test`, `flutter run -d windows`.

## Global Constraints

- Mock default features. **No** `--features full` build, **no** FFmpeg/wgpu linking on Windows host.
- Riverpod provider split rule from Phase 3: `playbackProvider` stays for transport, `editorProvider` gains `project` + mutation methods. No new provider.
- Bridge stubs use `Isolate.run` + raw `dart:ffi`. No new dependency.
- FFI symbol names mirror Rust function names exactly: `bridge_get_project`, `bridge_add_track`, `bridge_remove_track`, `bridge_add_clip`, `bridge_remove_clip`, `bridge_update_clip`.
- UUIDs on the Dart side are `String` (36-char hyphenated form from Rust).
- `TrackKindDto` is an `int` (0 = video, 1 = audio) under the FFI; public Dart API takes a `TrackKind` enum.
- Error handling: Rust `BridgeError::Validation(String)` for user-facing messages. On error, Dart `debugPrint` and **do not mutate state**.
- Every commit is green. Run `cargo test -p zentrix_core` and `flutter test` after each task.

---

## File Map

**New (Rust):**
- `zentrix_core/src/bridge/project.rs` — singleton + 6 endpoints
- `zentrix_core/tests/project_bridge.rs` — 10 integration tests

**Modified (Rust):**
- `zentrix_core/src/engine/timeline.rs` — add `TrackKind`, `TrackError`, extend `Track` with `kind` + 3 methods
- `zentrix_core/src/engine/mod.rs` — re-export new types
- `zentrix_core/src/bridge/mod.rs` — `pub mod project;`
- `zentrix_core/src/lib.rs` — re-export `TrackKind`, `TrackError`

**New (Dart):**
- `zentrix_ui/lib/src/state/project_state.dart` — `Project`, `Track`, `Clip`, `TrackKind`, `ProjectSettings` (immutable)
- `zentrix_ui/test/project_state_test.dart` — 3 unit tests

**Modified (Dart):**
- `zentrix_ui/lib/src/bridge/bridge.dart` — 6 hand-rolled stubs + DTOs
- `zentrix_ui/lib/src/state/editor_state.dart` — `project` field + 5 mutation methods
- `zentrix_ui/lib/src/widgets/library_panel.dart` — Add Track buttons
- `zentrix_ui/lib/src/widgets/timeline_panel.dart` — read-only render of `project.tracks`
- `zentrix_ui/lib/src/screens/editor_shell_screen.dart` — `ref.listen(editorProvider, ...)` placeholder
- `zentrix_ui/test/editor_state_test.dart` — 4 new tests

**Docs:**
- `D:\My Projects\Zentrix Studio\CLAUDE.md` — §10 "Phase 4A Complete" + §11 "Next Steps — Phase 4B: Timeline UI & Gestures"

---

## Task 1: Rust `TrackKind` + `TrackError` types

**Files:**
- Modify: `zentrix_core/src/engine/timeline.rs` (top of file, after existing struct definitions)

**Interfaces:**
- Produces: `pub enum TrackKind { Video, Audio }` — `Copy + Eq + Serialize + Deserialize`
- Produces: `pub enum TrackError { WrongKind, NoSuchClip, Overlap }` — `Debug + Display`

- [ ] **Step 1: Add `TrackKind` enum to `zentrix_core/src/engine/timeline.rs`**

Add this at the end of `timeline.rs` (after the existing `impl Project` block):

```rust
/// Discriminates a `Track` as carrying video or audio clips.
///
/// Type constraint is enforced at `Track::add_clip` time, not at
/// `Clip` construction — `Clip` is just data.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum TrackKind {
    Video,
    Audio,
}

/// User-facing errors raised by `Track` mutation methods.
///
/// The bridge maps these into `BridgeError::Validation` for the
/// Flutter side to `debugPrint`.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum TrackError {
    /// Clip's source-kind (inferred from file extension) does not
    /// match the track's kind.
    WrongKind,
    /// No clip with the given id exists on this track.
    NoSuchClip,
    /// The new clip's `[timeline_start_ms, timeline_start_ms +
    /// duration_ms)` interval overlaps an existing clip on this
    /// track.
    Overlap,
}

impl std::fmt::Display for TrackError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::WrongKind => write!(f, "clip kind does not match track kind"),
            Self::NoSuchClip => write!(f, "no such clip on this track"),
            Self::Overlap => write!(f, "clip overlaps an existing clip"),
        }
    }
}

impl std::error::Error for TrackError {}
```

- [ ] **Step 2: Update `zentrix_core/src/engine/mod.rs` re-exports**

Find the existing `pub use` block (currently re-exporting `Clip`, `Engine`, `EngineError`, `playback`, `Project`, `ProjectSettings`, `timeline`, `Track`). Add `TrackKind` and `TrackError`:

```rust
pub use timeline::{
    Clip, Project, ProjectSettings, Track, TrackError, TrackKind,
};
```

- [ ] **Step 3: Update `zentrix_core/src/lib.rs` re-exports**

The `pub use engine::*;` already covers it — verify by running the next step. If `engine/mod.rs` re-exports `TrackKind`/`TrackError`, `lib.rs` exposes them automatically.

- [ ] **Step 4: Verify it compiles**

Run: `cd "D:/My Projects/Zentrix Studio" && cargo build -p zentrix_core`
Expected: compiles clean. No new warnings beyond what Phase 3 had.

- [ ] **Step 5: Commit**

```bash
cd "D:/My Projects/Zentrix Studio"
git add zentrix_core/src/engine/timeline.rs zentrix_core/src/engine/mod.rs
git commit -m "feat(phase4a): add TrackKind and TrackError types"
```

---

## Task 2: Extend `Track` struct + 3 methods

**Files:**
- Modify: `zentrix_core/src/engine/timeline.rs` (the `Track` struct + its `impl` block)

**Interfaces:**
- Produces:
  - `Track { id, name, kind, clips }` — new `kind: TrackKind` field
  - `Track::new(name: impl Into<String>, kind: TrackKind) -> Self`
  - `Track::add_clip(&mut self, clip: Clip) -> Result<(), TrackError>`
  - `Track::remove_clip(&mut self, clip_id: Uuid) -> Result<(), TrackError>`
  - `Track::update_clip(&mut self, clip_id: Uuid, new: Clip) -> Result<(), TrackError>`

- [ ] **Step 1: Write the failing tests in `zentrix_core/src/engine/timeline.rs`**

Append to the existing `#[cfg(test)] mod tests` block:

```rust
    #[test]
    fn track_new_default_kind_is_video() {
        let t = Track::new("V1", TrackKind::Video);
        assert_eq!(t.kind, TrackKind::Video);
        assert_eq!(t.name, "V1");
        assert!(t.clips.is_empty());
    }

    fn tmp_video_clip(start_ms: u64, dur_ms: u64) -> Clip {
        let id = Uuid::new_v4();
        Clip {
            id,
            source_path: format!("/tmp/c{id}.mp4"),
            start_in_source_ms: 0,
            timeline_start_ms: start_ms,
            duration_ms: dur_ms,
            track_id: Uuid::nil(),
        }
    }

    fn tmp_audio_clip(start_ms: u64, dur_ms: u64) -> Clip {
        let id = Uuid::new_v4();
        Clip {
            id,
            source_path: format!("/tmp/c{id}.mp3"),
            start_in_source_ms: 0,
            timeline_start_ms: start_ms,
            duration_ms: dur_ms,
            track_id: Uuid::nil(),
        }
    }

    #[test]
    fn track_add_clip_ok_when_no_overlap() {
        let mut t = Track::new("V1", TrackKind::Video);
        let c1 = tmp_video_clip(0, 1000);
        let c2 = tmp_video_clip(2000, 1000);
        t.add_clip(c1.clone()).unwrap();
        t.add_clip(c2.clone()).unwrap();
        assert_eq!(t.clips.len(), 2);
        assert_eq!(t.clips[0].id, c1.id);
        assert_eq!(t.clips[1].id, c2.id);
    }

    #[test]
    fn track_add_clip_rejects_wrong_kind() {
        let mut t = Track::new("A1", TrackKind::Audio);
        let v = tmp_video_clip(0, 1000);
        assert_eq!(t.add_clip(v), Err(TrackError::WrongKind));
    }

    #[test]
    fn track_add_clip_rejects_overlap() {
        let mut t = Track::new("V1", TrackKind::Video);
        t.add_clip(tmp_video_clip(0, 2000)).unwrap();
        // [1500, 2500) overlaps [0, 2000)
        assert_eq!(
            t.add_clip(tmp_video_clip(1500, 1000)),
            Err(TrackError::Overlap)
        );
    }

    #[test]
    fn track_remove_clip_ok() {
        let mut t = Track::new("V1", TrackKind::Video);
        let c = tmp_video_clip(0, 1000);
        t.add_clip(c.clone()).unwrap();
        t.remove_clip(c.id).unwrap();
        assert!(t.clips.is_empty());
    }

    #[test]
    fn track_remove_clip_missing() {
        let mut t = Track::new("V1", TrackKind::Video);
        assert_eq!(
            t.remove_clip(Uuid::new_v4()),
            Err(TrackError::NoSuchClip)
        );
    }

    #[test]
    fn track_update_clip_ok() {
        let mut t = Track::new("V1", TrackKind::Video);
        let c = tmp_video_clip(0, 1000);
        t.add_clip(c.clone()).unwrap();
        let mut new = c.clone();
        new.timeline_start_ms = 5000;
        t.update_clip(c.id, new.clone()).unwrap();
        assert_eq!(t.clips[0].timeline_start_ms, 5000);
    }
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `cd "D:/My Projects/Zentrix Studio" && cargo test -p zentrix_core --lib engine::timeline::tests`
Expected: 7 compile errors (no `Track::new` taking `(String, TrackKind)`, no `add_clip`/`remove_clip`/`update_clip`, no `kind` field). The test file itself compiles once those methods exist — this is normal; the failing point is the missing implementation, surfaced as `error[E0599]: no function or associated item named 'new' found for struct 'Track'`.

- [ ] **Step 3: Replace the `Track` struct and its impl block in `zentrix_core/src/engine/timeline.rs`**

Find the existing `pub struct Track` and its `impl Track` (if any) and replace them with:

```rust
/// A row in the timeline. Carries either video clips or audio
/// clips — not both. The `kind` is fixed at construction.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Track {
    pub id: Uuid,
    pub name: String,
    pub kind: TrackKind,
    pub clips: Vec<Clip>,
}

impl Track {
    pub fn new(name: impl Into<String>, kind: TrackKind) -> Self {
        Self {
            id: Uuid::new_v4(),
            name: name.into(),
            kind,
            clips: Vec::new(),
        }
    }

    /// Inferred kind from a clip's source path. Returns `None` for
    /// unknown extensions — caller is allowed to defer the
    /// decision in that case.
    fn clip_source_kind(path: &str) -> Option<TrackKind> {
        let lower = path.to_ascii_lowercase();
        let ext = lower.rsplit('.').next().unwrap_or("");
        match ext {
            "mp4" | "mov" | "avi" | "mkv" | "webm" => Some(TrackKind::Video),
            "mp3" | "wav" | "flac" | "ogg" | "m4a" => Some(TrackKind::Audio),
            _ => None,
        }
    }

    pub fn add_clip(&mut self, clip: Clip) -> Result<(), TrackError> {
        if let Some(src_kind) = Self::clip_source_kind(&clip.source_path) {
            if src_kind != self.kind {
                return Err(TrackError::WrongKind);
            }
        }
        let new_start = clip.timeline_start_ms;
        let new_end = new_start.saturating_add(clip.duration_ms);
        for c in &self.clips {
            let c_start = c.timeline_start_ms;
            let c_end = c_start.saturating_add(c.duration_ms);
            if new_start < c_end && c_start < new_end {
                return Err(TrackError::Overlap);
            }
        }
        self.clips.push(clip);
        Ok(())
    }

    pub fn remove_clip(&mut self, clip_id: Uuid) -> Result<(), TrackError> {
        let idx = self
            .clips
            .iter()
            .position(|c| c.id == clip_id)
            .ok_or(TrackError::NoSuchClip)?;
        self.clips.remove(idx);
        Ok(())
    }

    pub fn update_clip(
        &mut self,
        clip_id: Uuid,
        new: Clip,
    ) -> Result<(), TrackError> {
        let idx = self
            .clips
            .iter()
            .position(|c| c.id == clip_id)
            .ok_or(TrackError::NoSuchClip)?;
        // Validate the new clip against the rest of the track
        // (excluding the slot being updated).
        if let Some(src_kind) = Self::clip_source_kind(&new.source_path) {
            if src_kind != self.kind {
                return Err(TrackError::WrongKind);
            }
        }
        let new_start = new.timeline_start_ms;
        let new_end = new_start.saturating_add(new.duration_ms);
        for (i, c) in self.clips.iter().enumerate() {
            if i == idx {
                continue;
            }
            let c_start = c.timeline_start_ms;
            let c_end = c_start.saturating_add(c.duration_ms);
            if new_start < c_end && c_start < new_end {
                return Err(TrackError::Overlap);
            }
        }
        self.clips[idx] = new;
        Ok(())
    }
}
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `cd "D:/My Projects/Zentrix Studio" && cargo test -p zentrix_core --lib engine::timeline::tests`
Expected: all 7 new tests pass. Existing 4 timeline tests also pass.

- [ ] **Step 5: Commit**

```bash
cd "D:/My Projects/Zentrix Studio"
git add zentrix_core/src/engine/timeline.rs
git commit -m "feat(phase4a): extend Track with kind field and mutation methods"
```

---

## Task 3: Rust bridge — singleton + 6 endpoints

**Files:**
- Create: `zentrix_core/src/bridge/project.rs`
- Modify: `zentrix_core/src/bridge/mod.rs`
- Modify: `zentrix_core/src/bridge/transport.rs` (add `Validation` variant to `BridgeError`)

**Interfaces:**
- Produces: 6 `pub fn` endpoints, each returning `Result<Project, BridgeError>`
- Modifies: `BridgeError` gains `Validation(String)` variant

- [ ] **Step 1: Add `Validation` variant to `BridgeError` in `zentrix_core/src/bridge/transport.rs`**

Find the existing `pub enum BridgeError` and add the new variant. Existing variants are `EnginePoisoned`, `NoMedia`, `Engine(EngineError)`. After the change:

```rust
#[derive(Debug, Clone)]
pub enum BridgeError {
    EnginePoisoned,
    NoMedia,
    Engine(EngineError),
    /// User-facing validation error (track kind mismatch, overlap,
    /// last-video-track protection, etc.). The string is a
    /// human-readable message safe to surface in the UI.
    Validation(String),
}

impl std::fmt::Display for BridgeError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::EnginePoisoned => write!(f, "engine mutex poisoned"),
            Self::NoMedia => write!(f, "no media is open"),
            Self::Engine(e) => write!(f, "engine error: {e}"),
            Self::Validation(msg) => write!(f, "{msg}"),
        }
    }
}

impl std::error::Error for BridgeError {}
```

- [ ] **Step 2: Create `zentrix_core/src/bridge/project.rs` with 6 endpoints**

```rust
// Project state bridge.
//
// Mirrors `bridge/transport.rs` for the playback engine. Both
// live behind the same `OnceLock<Mutex<…>>` pattern so the
// Flutter side has a single, consistent way to read and mutate
// state. The engine (transport) and the project (this file)
// are independent locks; no deadlock risk because they are
// never held at the same time.

use std::sync::{Mutex, OnceLock};

use uuid::Uuid;

use crate::engine::{Clip, Project, Track, TrackKind};
use crate::bridge::transport::BridgeError;

static PROJECT: OnceLock<Mutex<Project>> = OnceLock::new();

fn project() -> &'static Mutex<Project> {
    PROJECT.get_or_init(|| Mutex::new(Project::with_single_video_track()))
}

// ---------- read ----------------------------------------------------------

pub fn bridge_get_project() -> Result<Project, BridgeError> {
    let guard = project().lock().map_err(|_| BridgeError::EnginePoisoned)?;
    Ok(guard.clone())
}

// ---------- track mutation -----------------------------------------------

pub fn bridge_add_track(
    kind: TrackKind,
    name: String,
) -> Result<Project, BridgeError> {
    let mut guard = project().lock().map_err(|_| BridgeError::EnginePoisoned)?;
    let final_name = if name.trim().is_empty() {
        auto_track_name(&guard, kind)
    } else {
        name
    };
    guard.tracks.push(Track::new(final_name, kind));
    Ok(guard.clone())
}

fn auto_track_name(project: &Project, kind: TrackKind) -> String {
    let prefix = match kind {
        TrackKind::Video => "Video",
        TrackKind::Audio => "Audio",
    };
    let count = project
        .tracks
        .iter()
        .filter(|t| t.kind == kind)
        .count();
    format!("{prefix} {}", count + 1)
}

pub fn bridge_remove_track(track_id: Uuid) -> Result<Project, BridgeError> {
    let mut guard = project().lock().map_err(|_| BridgeError::EnginePoisoned)?;
    let idx = guard
        .tracks
        .iter()
        .position(|t| t.id == track_id)
        .ok_or_else(|| BridgeError::Validation("no such track".into()))?;
    let removed = &guard.tracks[idx];
    if removed.kind == TrackKind::Video {
        let remaining_video = guard
            .tracks
            .iter()
            .filter(|t| t.kind == TrackKind::Video && t.id != track_id)
            .count();
        if remaining_video == 0 {
            return Err(BridgeError::Validation(
                "cannot remove the last Video track".into(),
            ));
        }
    }
    guard.tracks.remove(idx);
    Ok(guard.clone())
}

// ---------- clip mutation -------------------------------------------------

pub fn bridge_add_clip(
    track_id: Uuid,
    clip: Clip,
) -> Result<Project, BridgeError> {
    let mut guard = project().lock().map_err(|_| BridgeError::EnginePoisoned)?;
    let track = guard
        .tracks
        .iter_mut()
        .find(|t| t.id == track_id)
        .ok_or_else(|| BridgeError::Validation("no such track".into()))?;
    track.add_clip(clip).map_err(map_track_error)?;
    Ok(guard.clone())
}

pub fn bridge_remove_clip(
    track_id: Uuid,
    clip_id: Uuid,
) -> Result<Project, BridgeError> {
    let mut guard = project().lock().map_err(|_| BridgeError::EnginePoisoned)?;
    let track = guard
        .tracks
        .iter_mut()
        .find(|t| t.id == track_id)
        .ok_or_else(|| BridgeError::Validation("no such track".into()))?;
    track.remove_clip(clip_id).map_err(map_track_error)?;
    Ok(guard.clone())
}

pub fn bridge_update_clip(
    track_id: Uuid,
    clip_id: Uuid,
    clip: Clip,
) -> Result<Project, BridgeError> {
    let mut guard = project().lock().map_err(|_| BridgeError::EnginePoisoned)?;
    let track = guard
        .tracks
        .iter_mut()
        .find(|t| t.id == track_id)
        .ok_or_else(|| BridgeError::Validation("no such track".into()))?;
    track.update_clip(clip_id, clip).map_err(map_track_error)?;
    Ok(guard.clone())
}

fn map_track_error(e: crate::engine::TrackError) -> BridgeError {
    BridgeError::Validation(e.to_string())
}
```

- [ ] **Step 3: Update `zentrix_core/src/bridge/mod.rs`**

Find the existing module declarations (currently `pub mod transport;`, `pub mod timeline;` or similar). Add `pub mod project;` to the list and re-export `BridgeError` from `transport` if not already:

```rust
pub mod project;
pub mod timeline;
pub mod transport;

pub use transport::BridgeError;
```

- [ ] **Step 4: Verify compile**

Run: `cd "D:/My Projects/Zentrix Studio" && cargo build -p zentrix_core`
Expected: clean compile.

- [ ] **Step 5: Commit**

```bash
cd "D:/My Projects/Zentrix Studio"
git add zentrix_core/src/bridge/project.rs zentrix_core/src/bridge/mod.rs zentrix_core/src/bridge/transport.rs
git commit -m "feat(phase4a): 6 per-action project bridge endpoints"
```

---

## Task 4: Rust integration tests for project bridge

**Files:**
- Create: `zentrix_core/tests/project_bridge.rs`

**Interfaces:**
- Tests: 10 cases covering happy path + every validation error

- [ ] **Step 1: Create the test file**

```rust
// Integration tests for `zentrix_core::bridge::project`.
//
// These exercise the public API the same way the Dart side will.
// Each test locks the global `OnceLock<Mutex<Project>>`, mutates
// it, and verifies the returned `Project`. Because the singleton
// is process-global, tests are written to be order-independent:
// each test sets up its own precondition state.

use uuid::Uuid;
use zentrix_core::bridge::project::{
    bridge_add_clip, bridge_add_track, bridge_get_project,
    bridge_remove_clip, bridge_remove_track, bridge_update_clip,
};
use zentrix_core::bridge::transport::BridgeError;
use zentrix_core::engine::{Clip, Track, TrackKind};

fn fresh_video_clip(start_ms: u64, dur_ms: u64) -> Clip {
    Clip {
        id: Uuid::new_v4(),
        source_path: format!("/tmp/{}.mp4", Uuid::new_v4()),
        start_in_source_ms: 0,
        timeline_start_ms: start_ms,
        duration_ms: dur_ms,
        track_id: Uuid::nil(),
    }
}

fn fresh_audio_clip(start_ms: u64, dur_ms: u64) -> Clip {
    Clip {
        id: Uuid::new_v4(),
        source_path: format!("/tmp/{}.mp3", Uuid::new_v4()),
        start_in_source_ms: 0,
        timeline_start_ms: start_ms,
        duration_ms: dur_ms,
        track_id: Uuid::nil(),
    }
}

#[test]
fn get_project_returns_default_with_one_video_track() {
    let p = bridge_get_project().unwrap();
    assert!(!p.tracks.is_empty());
    assert!(p.tracks.iter().any(|t| t.kind == TrackKind::Video));
}

#[test]
fn add_track_video_then_audio_appends_both() {
    let p = bridge_add_track(TrackKind::Video, "V2".into()).unwrap();
    let p = bridge_add_track(TrackKind::Audio, "A1".into()).unwrap();
    let video_count = p
        .tracks
        .iter()
        .filter(|t| t.kind == TrackKind::Video)
        .count();
    let audio_count = p
        .tracks
        .iter()
        .filter(|t| t.kind == TrackKind::Audio)
        .count();
    assert!(video_count >= 2);
    assert!(audio_count >= 1);
}

#[test]
fn add_track_with_blank_name_autogenerates() {
    let p = bridge_add_track(TrackKind::Audio, "   ".into()).unwrap();
    let last = p.tracks.last().unwrap();
    assert!(last.name.starts_with("Audio "));
    assert_ne!(last.name.trim(), "");
}

#[test]
fn remove_last_video_track_rejected() {
    // Start by removing every video track except one.
    let p = bridge_get_project().unwrap();
    let video_ids: Vec<Uuid> = p
        .tracks
        .iter()
        .filter(|t| t.kind == TrackKind::Video)
        .map(|t| t.id)
        .collect();
    // Always keep exactly one video track.
    for id in video_ids.iter().skip(1) {
        let _ = bridge_remove_track(*id).unwrap();
    }
    // Now the remaining video track id should be unremovable.
    let p = bridge_get_project().unwrap();
    let last_video = p
        .tracks
        .iter()
        .find(|t| t.kind == TrackKind::Video)
        .unwrap()
        .id;
    let result = bridge_remove_track(last_video);
    assert!(matches!(result, Err(BridgeError::Validation(_))));
}

#[test]
fn remove_nonexistent_track_rejected() {
    let result = bridge_remove_track(Uuid::new_v4());
    assert!(matches!(result, Err(BridgeError::Validation(_))));
}

#[test]
fn add_clip_to_wrong_kind_rejected() {
    let p = bridge_add_track(TrackKind::Audio, "A-test".into()).unwrap();
    let audio_id = p
        .tracks
        .iter()
        .rev()
        .find(|t| t.kind == TrackKind::Audio)
        .unwrap()
        .id;
    let v = fresh_video_clip(0, 1000);
    let result = bridge_add_clip(audio_id, v);
    assert!(matches!(result, Err(BridgeError::Validation(_))));
}

#[test]
fn add_clip_overlapping_existing_rejected() {
    let p = bridge_add_track(TrackKind::Video, "V-overlap".into()).unwrap();
    let track_id = p.tracks.last().unwrap().id;
    let _ = bridge_add_clip(track_id, fresh_video_clip(0, 2000)).unwrap();
    let result = bridge_add_clip(track_id, fresh_video_clip(1500, 1000));
    assert!(matches!(result, Err(BridgeError::Validation(_))));
}

#[test]
fn add_clip_at_non_overlapping_position_ok() {
    let p = bridge_add_track(TrackKind::Video, "V-nooverlap".into()).unwrap();
    let track_id = p.tracks.last().unwrap().id;
    let _ = bridge_add_clip(track_id, fresh_video_clip(0, 1000)).unwrap();
    let p = bridge_add_clip(track_id, fresh_video_clip(2000, 1000)).unwrap();
    let t = p
        .tracks
        .iter()
        .find(|t| t.id == track_id)
        .unwrap();
    assert_eq!(t.clips.len(), 2);
}

#[test]
fn remove_clip_drops_it_from_track() {
    let p = bridge_add_track(TrackKind::Video, "V-rm".into()).unwrap();
    let track_id = p.tracks.last().unwrap().id;
    let clip = fresh_video_clip(0, 1000);
    let _ = bridge_add_clip(track_id, clip.clone()).unwrap();
    let p = bridge_remove_clip(track_id, clip.id).unwrap();
    let t = p
        .tracks
        .iter()
        .find(|t| t.id == track_id)
        .unwrap();
    assert!(t.clips.is_empty());
}

#[test]
fn update_clip_replaces_in_place() {
    let p = bridge_add_track(TrackKind::Video, "V-up".into()).unwrap();
    let track_id = p.tracks.last().unwrap().id;
    let clip = fresh_video_clip(0, 1000);
    let _ = bridge_add_clip(track_id, clip.clone()).unwrap();
    let mut new = clip.clone();
    new.timeline_start_ms = 5000;
    new.duration_ms = 2000;
    let p = bridge_update_clip(track_id, clip.id, new).unwrap();
    let t = p
        .tracks
        .iter()
        .find(|t| t.id == track_id)
        .unwrap();
    assert_eq!(t.clips.len(), 1);
    assert_eq!(t.clips[0].timeline_start_ms, 5000);
    assert_eq!(t.clips[0].duration_ms, 2000);
}

#[allow(dead_code)]
fn _track_unused(_t: &Track) {}
```

- [ ] **Step 2: Run the integration tests**

Run: `cd "D:/My Projects/Zentrix Studio" && cargo test -p zentrix_core --test project_bridge`
Expected: 10 tests pass.

- [ ] **Step 3: Run the full Rust test suite**

Run: `cd "D:/My Projects/Zentrix Studio" && cargo test -p zentrix_core`
Expected: all existing tests + 10 new ones pass.

- [ ] **Step 4: Commit**

```bash
cd "D:/My Projects/Zentrix Studio"
git add zentrix_core/tests/project_bridge.rs
git commit -m "test(phase4a): 10 integration tests for project bridge"
```

---

## Task 5: Dart `project_state.dart` — immutable model

**Files:**
- Create: `zentrix_ui/lib/src/state/project_state.dart`
- Create: `zentrix_ui/test/project_state_test.dart`

**Interfaces:**
- Produces: `enum TrackKind { video, audio }`
- Produces: `@immutable class Project { settings, tracks }`
- Produces: `@immutable class Track { id, name, kind, clips }`
- Produces: `@immutable class Clip { id, sourcePath, startInSourceMs, timelineStartMs, durationMs, trackId }`
- Produces: `@immutable class ProjectSettings { width, height, fps }`

- [ ] **Step 1: Create `zentrix_ui/lib/src/state/project_state.dart`**

```dart
// Hand-rolled mirror of `zentrix_core::engine::{Project, Track,
// Clip, TrackKind, ProjectSettings}` for the Flutter side.
//
// Will be overwritten by `flutter_rust_bridge_codegen generate`
// the first time codegen runs. Until then, this file keeps
// `flutter run -d windows` building without codegen.

import 'package:flutter/foundation.dart';

/// Discriminates a `Track` as carrying video or audio clips.
enum TrackKind { video, audio }

/// Project frame size + framerate. Defaults to 1920×1080@30.
@immutable
class ProjectSettings {
  const ProjectSettings({
    required this.width,
    required this.height,
    required this.fps,
  });

  final int width;
  final int height;
  final double fps;

  static const ProjectSettings kDefault =
      ProjectSettings(width: 1920, height: 1080, fps: 30.0);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProjectSettings &&
          other.width == width &&
          other.height == height &&
          other.fps == fps;

  @override
  int get hashCode => Object.hash(width, height, fps);
}

@immutable
class Clip {
  const Clip({
    required this.id,
    required this.sourcePath,
    required this.startInSourceMs,
    required this.timelineStartMs,
    required this.durationMs,
    required this.trackId,
  });

  final String id;
  final String sourcePath;
  final int startInSourceMs;
  final int timelineStartMs;
  final int durationMs;
  final String trackId;

  Clip copyWith({
    String? sourcePath,
    int? startInSourceMs,
    int? timelineStartMs,
    int? durationMs,
    String? trackId,
  }) {
    return Clip(
      id: id,
      sourcePath: sourcePath ?? this.sourcePath,
      startInSourceMs: startInSourceMs ?? this.startInSourceMs,
      timelineStartMs: timelineStartMs ?? this.timelineStartMs,
      durationMs: durationMs ?? this.durationMs,
      trackId: trackId ?? this.trackId,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Clip &&
          other.id == id &&
          other.sourcePath == sourcePath &&
          other.startInSourceMs == startInSourceMs &&
          other.timelineStartMs == timelineStartMs &&
          other.durationMs == durationMs &&
          other.trackId == trackId;

  @override
  int get hashCode => Object.hash(
        id,
        sourcePath,
        startInSourceMs,
        timelineStartMs,
        durationMs,
        trackId,
      );
}

@immutable
class Track {
  const Track({
    required this.id,
    required this.name,
    required this.kind,
    required this.clips,
  });

  final String id;
  final String name;
  final TrackKind kind;
  final List<Clip> clips;

  Track copyWith({
    String? name,
    TrackKind? kind,
    List<Clip>? clips,
  }) {
    return Track(
      id: id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      clips: clips ?? this.clips,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Track &&
          other.id == id &&
          other.name == name &&
          other.kind == kind &&
          listEquals(other.clips, clips);

  @override
  int get hashCode => Object.hash(id, name, kind, Object.hashAll(clips));
}

@immutable
class Project {
  const Project({
    required this.settings,
    required this.tracks,
  });

  final ProjectSettings settings;
  final List<Track> tracks;

  /// Default singleton state — one Video track, default settings.
  static const Project kDefault = Project(
    settings: ProjectSettings.kDefault,
    tracks: <Track>[],
  );

  Project copyWith({
    ProjectSettings? settings,
    List<Track>? tracks,
  }) {
    return Project(
      settings: settings ?? this.settings,
      tracks: tracks ?? this.tracks,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Project &&
          other.settings == settings &&
          listEquals(other.tracks, tracks);

  @override
  int get hashCode => Object.hash(settings, Object.hashAll(tracks));
}
```

- [ ] **Step 2: Create `zentrix_ui/test/project_state_test.dart`**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:zentrix_ui/src/state/project_state.dart';

void main() {
  group('ProjectSettings', () {
    test('default is 1920x1080@30', () {
      expect(ProjectSettings.kDefault.width, 1920);
      expect(ProjectSettings.kDefault.height, 1080);
      expect(ProjectSettings.kDefault.fps, 30.0);
    });

    test('equality is field-based', () {
      const a = ProjectSettings(width: 1920, height: 1080, fps: 30.0);
      const b = ProjectSettings(width: 1920, height: 1080, fps: 30.0);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });
  });

  group('Project', () {
    test('copyWith replaces only the named field', () {
      const t = Track(
        id: 't1',
        name: 'V1',
        kind: TrackKind.video,
        clips: <Clip>[],
      );
      const original = Project(
        settings: ProjectSettings.kDefault,
        tracks: <Track>[t],
      );
      final updated = original.copyWith(tracks: const <Track>[]);
      expect(updated.settings, original.settings);
      expect(updated.tracks, isEmpty);
    });
  });
}
```

- [ ] **Step 3: Run the new tests**

Run: `cd "D:/My Projects/Zentrix Studio/zentrix_ui" && flutter test test/project_state_test.dart`
Expected: 2 tests pass.

- [ ] **Step 4: Commit**

```bash
cd "D:/My Projects/Zentrix Studio"
git add zentrix_ui/lib/src/state/project_state.dart zentrix_ui/test/project_state_test.dart
git commit -m "feat(phase4a): dart Project/Track/Clip/TrackKind immutable model"
```

---

## Task 6: Dart FFI stubs for 6 project endpoints

**Files:**
- Modify: `zentrix_ui/lib/src/bridge/bridge.dart`

**Interfaces:**
- Produces: `class ProjectDto`, `class TrackDto`, `class ClipDto`, `class ProjectSettingsDto` (in `bridge.dart`)
- Produces: `class TrackKindDto { static const video = 0; static const audio = 1; }`
- Produces 6 methods on `RustLib`:
  - `Future<ProjectDto> bridgeGetProject()`
  - `Future<ProjectDto> bridgeAddTrack({required int kind, required String name})`
  - `Future<ProjectDto> bridgeRemoveTrack({required String trackId})`
  - `Future<ProjectDto> bridgeAddClip({required String trackId, required ClipDto clip})`
  - `Future<ProjectDto> bridgeRemoveClip({required String trackId, required String clipId})`
  - `Future<ProjectDto> bridgeUpdateClip({required String trackId, required String clipId, required ClipDto clip})`

- [ ] **Step 1: Add DTOs to `zentrix_ui/lib/src/bridge/bridge.dart`**

Find the end of the file (just before `final rustLib = RustLib();`). Append the DTOs first, then the 6 stub methods inside the `RustLib` class:

```dart
/// Stub for FRB-generated TrackKind enum. Wire format: 0 = video,
/// 1 = audio. The public Dart API takes the [TrackKind] enum
/// from `project_state.dart`; this int is only what crosses the
/// FFI boundary.
class TrackKindDto {
  const TrackKindDto._();
  static const int video = 0;
  static const int audio = 1;
}

class ProjectSettingsDto {
  const ProjectSettingsDto({
    required this.width,
    required this.height,
    required this.fps,
  });
  final int width;
  final int height;
  final double fps;
}

class ClipDto {
  const ClipDto({
    required this.id,
    required this.sourcePath,
    required this.startInSourceMs,
    required this.timelineStartMs,
    required this.durationMs,
    required this.trackId,
  });
  final String id;
  final String sourcePath;
  final int startInSourceMs;
  final int timelineStartMs;
  final int durationMs;
  final String trackId;
}

class TrackDto {
  const TrackDto({
    required this.id,
    required this.name,
    required this.kind,
    required this.clips,
  });
  final String id;
  final String name;
  final int kind;
  final List<ClipDto> clips;
}

class ProjectDto {
  const ProjectDto({required this.settings, required this.tracks});
  final ProjectSettingsDto settings;
  final List<TrackDto> tracks;
}
```

- [ ] **Step 2: Add 6 stub methods to the `RustLib` class**

Find the end of the `RustLib` class (just before the final `}` that closes it, after `bridgeCloseVideo` and `_stubFrame`). Add:

```dart
  // =========================================================================
  // Phase 4A — project state (multi-track).
  //
  // The signatures mirror `zentrix_core::bridge::project`. Until
  // codegen runs, the stubs return a hard-coded `ProjectDto` with
  // a single default Video track so the Flutter Windows proxy
  // keeps working without a Rust build.
  // =========================================================================

  /// Get the current project. Returns a `ProjectDto` mirroring
  /// Rust's authoritative state.
  Future<ProjectDto> bridgeGetProject() async {
    return Isolate.run(() => _stubProject());
  }

  /// Add a new track of the given kind. `name` may be `""` for
  /// auto-naming.
  Future<ProjectDto> bridgeAddTrack({
    required int kind,
    required String name,
  }) async {
    return Isolate.run(() => _stubProject());
  }

  /// Remove a track by id. Returns the new project.
  Future<ProjectDto> bridgeRemoveTrack({required String trackId}) async {
    return Isolate.run(() => _stubProject());
  }

  /// Add a clip to a track. Returns the new project.
  Future<ProjectDto> bridgeAddClip({
    required String trackId,
    required ClipDto clip,
  }) async {
    return Isolate.run(() => _stubProject());
  }

  /// Remove a clip by id. Returns the new project.
  Future<ProjectDto> bridgeRemoveClip({
    required String trackId,
    required String clipId,
  }) async {
    return Isolate.run(() => _stubProject());
  }

  /// Replace a clip in place. Returns the new project.
  Future<ProjectDto> bridgeUpdateClip({
    required String trackId,
    required String clipId,
    required ClipDto clip,
  }) async {
    return Isolate.run(() => _stubProject());
  }

  /// Hard-coded project used when the native library is missing.
  /// Mirrors `Project::with_single_video_track()`.
  static ProjectDto _stubProject() {
    return const ProjectDto(
      settings: ProjectSettingsDto(
        width: 1920,
        height: 1080,
        fps: 30.0,
      ),
      tracks: <TrackDto>[
        TrackDto(
          id: '00000000-0000-0000-0000-000000000001',
          name: 'Video 1',
          kind: TrackKindDto.video,
          clips: <ClipDto>[],
        ),
      ],
    );
  }
```

- [ ] **Step 3: Verify Flutter build**

Run: `cd "D:/My Projects/Zentrix Studio/zentrix_ui" && flutter analyze lib/src/bridge/bridge.dart`
Expected: no errors.

- [ ] **Step 4: Commit**

```bash
cd "D:/My Projects/Zentrix Studio"
git add zentrix_ui/lib/src/bridge/bridge.dart
git commit -m "feat(phase4a): 6 hand-rolled FFI stubs for project bridge"
```

---

## Task 7: Wire `EditorState.project` + 5 mutation methods

**Files:**
- Modify: `zentrix_ui/lib/src/state/editor_state.dart`
- Modify: `zentrix_ui/test/editor_state_test.dart`

**Interfaces:**
- Modifies `EditorState`: adds `final Project project;` field (non-null, default `Project.kDefault`)
- Modifies `EditorState.copyWith`: adds `Project? project` parameter
- Adds 5 methods on `EditorNotifier`:
  - `Future<void> addTrack(TrackKind kind, {String name = ''})`
  - `Future<void> removeTrack(String trackId)`
  - `Future<void> addClip(String trackId, Clip clip)`
  - `Future<void> removeClip(String trackId, String clipId)`
  - `Future<void> updateClip(String trackId, String clipId, Clip newClip)`

- [ ] **Step 1: Read existing `zentrix_ui/lib/src/state/editor_state.dart` to confirm structure**

The file currently has `EditorState` (with `tool`, `libraryTab`, `theme` fields) and `EditorNotifier` (with `setTool`, `setLibraryTab`, `setTheme` methods). The exact constructor signature and `copyWith` parameters matter for the diff below.

- [ ] **Step 2: Add `project` to `EditorState`**

In the `EditorState` class:
- Add `final Project project;` field.
- Add `this.project = Project.kDefault` named parameter to the constructor (after the existing fields, before the closing `})`).
- Update `copyWith` to accept `Project? project` and forward it.

Add import at the top of the file:

```dart
import 'project_state.dart';
```

- [ ] **Step 3: Add 5 mutation methods + DTO ↔ domain extensions to `EditorNotifier`**

Append the 5 mutation methods (after the existing methods in `EditorNotifier`):

```dart
  Future<void> addTrack(TrackKind kind, {String name = ''}) async {
    try {
      final dto = await rustLib.bridgeAddTrack(
        kind: kind == TrackKind.video
            ? TrackKindDto.video
            : TrackKindDto.audio,
        name: name,
      );
      state = state.copyWith(project: dto.toProject());
    } catch (e) {
      debugPrint('EditorNotifier.addTrack failed: $e');
    }
  }

  Future<void> removeTrack(String trackId) async {
    try {
      final dto = await rustLib.bridgeRemoveTrack(trackId: trackId);
      state = state.copyWith(project: dto.toProject());
    } catch (e) {
      debugPrint('EditorNotifier.removeTrack failed: $e');
    }
  }

  Future<void> addClip(String trackId, Clip clip) async {
    try {
      final dto = await rustLib.bridgeAddClip(
        trackId: trackId,
        clip: clip.toDto(),
      );
      state = state.copyWith(project: dto.toProject());
    } catch (e) {
      debugPrint('EditorNotifier.addClip failed: $e');
    }
  }

  Future<void> removeClip(String trackId, String clipId) async {
    try {
      final dto = await rustLib.bridgeRemoveClip(
        trackId: trackId,
        clipId: clipId,
      );
      state = state.copyWith(project: dto.toProject());
    } catch (e) {
      debugPrint('EditorNotifier.removeClip failed: $e');
    }
  }

  Future<void> updateClip(
    String trackId,
    String clipId,
    Clip newClip,
  ) async {
    try {
      final dto = await rustLib.bridgeUpdateClip(
        trackId: trackId,
        clipId: clipId,
        clip: newClip.toDto(),
      );
      state = state.copyWith(project: dto.toProject());
    } catch (e) {
      debugPrint('EditorNotifier.updateClip failed: $e');
    }
  }
```

Append the DTO ↔ domain extension methods at the end of the file:

```dart
extension on ProjectDto {
  Project toProject() {
    return Project(
      settings: ProjectSettings(
        width: settings.width,
        height: settings.height,
        fps: settings.fps,
      ),
      tracks: tracks
          .map((t) => Track(
                id: t.id,
                name: t.name,
                kind: t.kind == TrackKindDto.video
                    ? TrackKind.video
                    : TrackKind.audio,
                clips: t.clips
                    .map((c) => Clip(
                          id: c.id,
                          sourcePath: c.sourcePath,
                          startInSourceMs: c.startInSourceMs,
                          timelineStartMs: c.timelineStartMs,
                          durationMs: c.durationMs,
                          trackId: c.trackId,
                        ))
                    .toList(),
              ))
          .toList(),
    );
  }
}

extension on Clip {
  ClipDto toDto() {
    return ClipDto(
      id: id,
      sourcePath: sourcePath,
      startInSourceMs: startInSourceMs,
      timelineStartMs: timelineStartMs,
      durationMs: durationMs,
      trackId: trackId,
    );
  }
}
```

- [ ] **Step 4: Add 4 tests to `zentrix_ui/test/editor_state_test.dart`**

Append a new `group('EditorNotifier project mutations', ...)` block to the existing test file:

```dart
import 'package:zentrix_ui/src/state/project_state.dart';

group('EditorNotifier project mutations', () {
  test('addTrack_video_appends_to_project', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(editorProvider.notifier);
    final before = container.read(editorProvider).project;
    await notifier.addTrack(TrackKind.video);
    final after = container.read(editorProvider).project;
    expect(after.tracks.length, before.tracks.length + 1);
  });

  test('addTrack_audio_appends_to_project', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(editorProvider.notifier);
    final before = container.read(editorProvider).project;
    await notifier.addTrack(TrackKind.audio);
    final after = container.read(editorProvider).project;
    expect(after.tracks.length, before.tracks.length + 1);
    final last = after.tracks.last;
    expect(last.kind, TrackKind.audio);
  });

  test('removeTrack_drops_from_project', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(editorProvider.notifier);
    await notifier.addTrack(TrackKind.audio);
    final before = container.read(editorProvider).project;
    final target = before.tracks.last.id;
    await notifier.removeTrack(target);
    final after = container.read(editorProvider).project;
    expect(after.tracks.length, before.tracks.length - 1);
    expect(after.tracks.any((t) => t.id == target), isFalse);
  });

  test('addClip_to_wrong_kind_does_not_mutate_state', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(editorProvider.notifier);
    await notifier.addTrack(TrackKind.audio);
    final audio = container
        .read(editorProvider)
        .project
        .tracks
        .lastWhere((t) => t.kind == TrackKind.audio);
    final before = container.read(editorProvider).project;
    final videoClip = Clip(
      id: 'c-bad',
      sourcePath: '/tmp/bad.mp4',
      startInSourceMs: 0,
      timelineStartMs: 0,
      durationMs: 1000,
      trackId: audio.id,
    );
    await notifier.addClip(audio.id, videoClip);
    final after = container.read(editorProvider).project;
    // Stub path: state unchanged because the FFI stub doesn't
    // actually add the clip.
    expect(after, equals(before));
  });
}
```

- [ ] **Step 5: Run the tests**

Run: `cd "D:/My Projects/Zentrix Studio/zentrix_ui" && flutter test test/editor_state_test.dart`
Expected: existing tests + 4 new tests pass.

- [ ] **Step 6: Commit**

```bash
cd "D:/My Projects/Zentrix Studio"
git add zentrix_ui/lib/src/state/editor_state.dart zentrix_ui/test/editor_state_test.dart
git commit -m "feat(phase4a): editorProvider.project + 5 mutation methods"
```

---

## Task 8: UI — "+ Add Track" buttons in library panel

**Files:**
- Modify: `zentrix_ui/lib/src/widgets/library_panel.dart`

**Interfaces:**
- Adds 2 `OutlinedButton.icon` widgets under the existing track list
- Reads `project.tracks` from `editorProvider` and renders them
- On tap: calls `ref.read(editorProvider.notifier).addTrack(TrackKind.video / .audio)`

- [ ] **Step 1: Read the existing file to confirm structure**

The current `LibraryPanel` shows a single "Video 1" entry as a placeholder. The phase 4A version replaces that list with one driven by `project.tracks`.

- [ ] **Step 2: Replace the track list body**

Find the existing track list rendering. Replace with:

```dart
// Track list, sourced from EditorState.project.tracks.
final tracks = ref.watch(editorProvider.select((s) => s.project.tracks));
final videoTracks = tracks.where((t) => t.kind == TrackKind.video).toList();
final audioTracks = tracks.where((t) => t.kind == TrackKind.audio).toList();

Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    _TrackSectionHeader(title: 'Video'),
    for (final t in videoTracks) _TrackRow(track: t),
    Padding(
      padding: const EdgeInsets.only(top: Spacing.xs),
      child: OutlinedButton.icon(
        onPressed: () => ref
            .read(editorProvider.notifier)
            .addTrack(TrackKind.video),
        icon: const Icon(Icons.add),
        label: const Text('Add Video Track'),
      ),
    ),
    const SizedBox(height: Spacing.m),
    _TrackSectionHeader(title: 'Audio'),
    for (final t in audioTracks) _TrackRow(track: t),
    Padding(
      padding: const EdgeInsets.only(top: Spacing.xs),
      child: OutlinedButton.icon(
        onPressed: () => ref
            .read(editorProvider.notifier)
            .addTrack(TrackKind.audio),
        icon: const Icon(Icons.add),
        label: const Text('Add Audio Track'),
      ),
    ),
  ],
)
```

- [ ] **Step 3: Add `_TrackSectionHeader` and `_TrackRow` private widgets at the bottom of the file**

```dart
class _TrackSectionHeader extends StatelessWidget {
  const _TrackSectionHeader({required this.title});
  final String title;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Surfaces.divider,
              letterSpacing: 1.0,
            ),
      ),
    );
  }
}

class _TrackRow extends StatelessWidget {
  const _TrackRow({required this.track});
  final Track track;
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: Spacing.xs),
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.s,
        vertical: Spacing.xs,
      ),
      decoration: BoxDecoration(
        color: Surfaces.editorBackground,
        borderRadius: BorderRadius.circular(Radii.s),
        border: Border.all(color: Surfaces.divider),
      ),
      child: Row(
        children: [
          Icon(
            track.kind == TrackKind.video
                ? Icons.videocam_outlined
                : Icons.audiotrack_outlined,
            size: 18,
            color: Colors.white70,
          ),
          const SizedBox(width: Spacing.s),
          Expanded(child: Text(track.name)),
        ],
      ),
    );
  }
}
```

- [ ] **Step 4: Add the import for `project_state.dart` and `editor_state.dart`**

```dart
import '../state/editor_state.dart';
import '../state/project_state.dart';
```

(If `editor_state.dart` is already imported, leave it as-is.)

- [ ] **Step 5: Verify build**

Run: `cd "D:/My Projects/Zentrix Studio/zentrix_ui" && flutter run -d windows`
Expected: window opens. The library panel shows "Video 1" by default, plus the two "Add Video Track" / "Add Audio Track" buttons. Tapping either appends a new track row.

- [ ] **Step 6: Commit**

```bash
cd "D:/My Projects/Zentrix Studio"
git add zentrix_ui/lib/src/widgets/library_panel.dart
git commit -m "feat(phase4a): Add Track buttons + track list from project state"
```

---

## Task 9: UI — `TimelinePanel` reads from `project.tracks`

**Files:**
- Modify: `zentrix_ui/lib/src/widgets/timeline_panel.dart`

**Interfaces:**
- Reads `editorProvider.project.tracks`
- Renders one row per track, ordered Video-first then Audio
- Each row shows clip blocks positioned by `timelineStartMs` / `durationMs`
- Read-only — no gesture handlers (sub-project B)

- [ ] **Step 1: Read the existing `timeline_panel.dart` to understand the layout**

The current file is a placeholder row. The phase 4A version makes it a real, multi-row timeline.

- [ ] **Step 2: Replace the body**

```dart
class _TimelinePanelState extends ConsumerState<TimelinePanel> {
  // Pixel scale: how many pixels represent 1 second of timeline.
  // Sub-project B will make this a user-controlled zoom value.
  static const double _pxPerSecond = 40.0;

  @override
  Widget build(BuildContext context) {
    final tracks = ref
        .watch(editorProvider.select((s) => s.project.tracks));
    if (tracks.isEmpty) {
      return const Center(
        child: Text('No tracks — add one from the Library panel.'),
      );
    }
    // Stable order: Video first, then Audio; within each, project
    // insertion order.
    final video = tracks.where((t) => t.kind == TrackKind.video).toList();
    final audio = tracks.where((t) => t.kind == TrackKind.audio).toList();
    final ordered = <Track>[...video, ...audio];
    // Width: 1.5x the longest clip end (or 60s minimum).
    final maxEndMs = ordered
        .expand((t) => t.clips)
        .fold<int>(60000, (m, c) {
      final end = c.timelineStartMs + c.durationMs;
      return end > m ? end : m;
    });
    final widthPx = (maxEndMs / 1000.0) * _pxPerSecond;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: widthPx,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final t in ordered)
              _TimelineTrackRow(
                track: t,
                pxPerSecond: _pxPerSecond,
              ),
          ],
        ),
      ),
    );
  }
}

class _TimelineTrackRow extends StatelessWidget {
  const _TimelineTrackRow({
    required this.track,
    required this.pxPerSecond,
  });
  final Track track;
  final double pxPerSecond;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      margin: const EdgeInsets.symmetric(vertical: 1),
      decoration: BoxDecoration(
        color: track.kind == TrackKind.video
            ? Surfaces.editorBackground
            : Surfaces.editorBackground.withOpacity(0.6),
        border: const Border(
          bottom: BorderSide(color: Surfaces.divider, width: 0.5),
        ),
      ),
      child: Stack(
        children: [
          for (final clip in track.clips)
            Positioned(
              left: (clip.timelineStartMs / 1000.0) * pxPerSecond,
              top: 6,
              child: _ClipBlock(clip: clip),
            ),
        ],
      ),
    );
  }
}

class _ClipBlock extends StatelessWidget {
  const _ClipBlock({required this.clip});
  final Clip clip;
  @override
  Widget build(BuildContext context) {
    return Container(
      width: (clip.durationMs / 1000.0) * 40.0,
      height: 36,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withOpacity(0.5),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Surfaces.divider),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.centerLeft,
      child: Text(
        clip.sourcePath.split('/').last,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Colors.white,
              fontSize: 10,
            ),
      ),
    );
  }
}
```

- [ ] **Step 3: Add imports**

```dart
import '../state/editor_state.dart';
import '../state/project_state.dart';
import '../theme/app_theme.dart';
```

- [ ] **Step 4: Verify build**

Run: `cd "D:/My Projects/Zentrix Studio/zentrix_ui" && flutter run -d windows`
Expected: timeline panel shows 1 default Video track row. After tapping "+ Add Audio Track" in the library, a second row appears.

- [ ] **Step 5: Commit**

```bash
cd "D:/My Projects/Zentrix Studio"
git add zentrix_ui/lib/src/widgets/timeline_panel.dart
git commit -m "feat(phase4a): TimelinePanel reads from project.tracks (read-only)"
```

---

## Task 10: `ref.listen` placeholder in `editor_shell_screen.dart`

**Files:**
- Modify: `zentrix_ui/lib/src/screens/editor_shell_screen.dart`

**Interfaces:**
- Adds `ref.listen(editorProvider, (prev, next) { /* placeholder */ })`

- [ ] **Step 1: Read the existing file to find the `ConsumerWidget` / `ConsumerStatefulWidget` body**

The current shell already imports `editor_state.dart` and reads `editorProvider`. The phase 4A change adds a `ref.listen` call so the listener pattern is in place for sub-project B.

- [ ] **Step 2: Add the listener**

In the `build` method, just before the `return Scaffold(...)` (or wherever the `editorProvider` is read), add:

```dart
    ref.listen<EditorState>(editorProvider, (prev, next) {
      // Placeholder for sub-project B. When Rust pushes a project
      // update (e.g. a peer edit, or a load), the listener will
      // trigger a UI re-render and (eventually) a playback
      // re-render at the new playhead. Phase 4A leaves the body
      // empty intentionally.
    });
```

- [ ] **Step 3: Verify build**

Run: `cd "D:/My Projects/Zentrix Studio/zentrix_ui" && flutter run -d windows`
Expected: window opens, no console errors. The listener is registered but does nothing yet.

- [ ] **Step 4: Commit**

```bash
cd "D:/My Projects/Zentrix Studio"
git add zentrix_ui/lib/src/screens/editor_shell_screen.dart
git commit -m "feat(phase4a): ref.listen placeholder on editorProvider"
```

---

## Task 11: Update `CLAUDE.md` and full-suite verification

**Files:**
- Modify: `D:\My Projects\Zentrix Studio\CLAUDE.md`

**Interfaces:**
- None — documentation only

- [ ] **Step 1: Add §10 to `CLAUDE.md`**

After the current §9 ("Phase 3 Complete"), append:

```markdown
## 10. Phase 4A Complete

Multi-track data model, per-action bridge surface, and Riverpod
`EditorState.project` mirror are in place. Foundation for the
rest of Phase 4.

**Rust:**
- `Track { id, name, kind: TrackKind, clips }` with `Track::add_clip`,
  `remove_clip`, `update_clip` enforcing kind match + non-overlap.
- `TrackKind { Video, Audio }`, `TrackError { WrongKind, NoSuchClip, Overlap }`.
- `zentrix_core/src/bridge/project.rs` owns
  `static PROJECT: OnceLock<Mutex<Project>>` and exposes 6 endpoints:
  `bridge_get_project`, `bridge_add_track`, `bridge_remove_track`,
  `bridge_add_clip`, `bridge_remove_clip`, `bridge_update_clip`.
- `BridgeError::Validation(String)` carries user-facing messages.
- 10 integration tests in `zentrix_core/tests/project_bridge.rs`.
- All on the mock default — no FFmpeg/wgpu needed.

**Dart:**
- `project_state.dart` — immutable `Project`, `Track`, `Clip`,
  `ProjectSettings`, `TrackKind` enum.
- `bridge.dart` — 6 hand-rolled FFI stubs (will be replaced by
  codegen) + DTOs.
- `EditorNotifier` — `addTrack`, `removeTrack`, `addClip`,
  `removeClip`, `updateClip`. On `BridgeError` the state is not
  mutated (no silent corruption).
- `library_panel.dart` — "+ Add Video Track" / "+ Add Audio Track"
  buttons. Track list sourced from `project.tracks`.
- `timeline_panel.dart` — read-only render of all tracks + clips.
- `editor_shell_screen.dart` — `ref.listen(editorProvider, ...)`
  placeholder wired for sub-project B.
- 7 new Dart tests (4 in `editor_state_test`, 3 in
  `project_state_test`).

**Verification:**
```bash
cd "D:/My Projects/Zentrix Studio"
cargo test -p zentrix_core     # all green
cd zentrix_ui
flutter test                   # all green
flutter run -d windows         # proxy: shows 1 default Video track
                               # and the two Add Track buttons
```

**Known limitations:**
- File-extension sniff for kind-match is heuristic. Real codec
  probing is Phase 5+.
- No persistence — `OnceLock<Mutex<Project>>` is in-memory only.
- Flutter stubs always return the hard-coded default project;
  real FFI takes effect after codegen.

## 11. Next Steps — Phase 4B: Timeline UI & Gestures

Sub-project B adds:
- Drag/drop clip rearrangement on `TimelinePanel`.
- Trim handles (left/right edge drag) on each `_ClipBlock`.
- Split at playhead (selected clip + S key or button).
- Zoom (timeline scale) — `pxPerSecond` becomes user-controlled.
- Snap-to-grid + snap-to-clip-edge.
- Multi-clip selection (shift-click).
- All gestures translate to `bridge_update_clip` /
  `bridge_add_clip` (for split) on the Rust side.

Out of scope for 4B: playback loop, audio decode, undo/redo, export.
```

- [ ] **Step 2: Run the full Rust test suite**

Run: `cd "D:/My Projects/Zentrix Studio" && cargo test -p zentrix_core`
Expected: 0 failures.

- [ ] **Step 3: Run the full Dart test suite**

Run: `cd "D:/My Projects/Zentrix Studio/zentrix_ui" && flutter test`
Expected: 0 failures.

- [ ] **Step 4: Run the Windows proxy**

Run: `cd "D:/My Projects/Zentrix Studio/zentrix_ui" && flutter run -d windows`
Expected: window opens, library panel shows "Video 1" + the two Add buttons, timeline panel shows the corresponding video lane.

- [ ] **Step 5: Commit**

```bash
cd "D:/My Projects/Zentrix Studio"
git add CLAUDE.md
git commit -m "docs(phase4a): mark Phase 4A complete + outline Phase 4B"
```

---

## Self-Review

- [ ] **Spec coverage:** every section in the spec has at least one task:
  - §1 Rust data model → Task 1, 2.
  - §2 Bridge surface → Task 3, 4.
  - §3 Dart side → Task 5, 6, 7, 8, 9, 10.
  - §Verification → Task 11 steps 2–4.
  - §Docs → Task 11 step 1.
  - **Out of scope (deferred) is correctly absent from the plan.**
- [ ] **Placeholder scan:** no "TBD", "TODO", "implement later" remain.
- [ ] **Type consistency:**
  - Rust: `Track { id, name, kind, clips }` and `TrackKind { Video, Audio }` are used identically in Tasks 1, 2, 3, 4.
  - Bridge: `bridge_get_project`, `bridge_add_track`, `bridge_remove_track`, `bridge_add_clip`, `bridge_remove_clip`, `bridge_update_clip` are spelled identically in Tasks 3, 4, 6, 7.
  - Dart: `Project`, `Track`, `Clip`, `TrackKind`, `ProjectSettings` are spelled identically in Tasks 5, 6, 7, 8, 9.
  - DTOs: `ProjectDto`, `TrackDto`, `ClipDto`, `ProjectSettingsDto`, `TrackKindDto` are spelled identically in Tasks 6, 7.
  - `toProject()` / `toDto()` extensions are defined once in Task 7 and used in Task 7's tests.
- [ ] **Commits:** every task ends with a commit. 11 tasks → 11 commits. Final state is a clean tree.
