# Phase 4A — Multi-Track Data Model & Bridge Surface

**Date:** 2026-07-13
**Phase:** 4A of 3 (A: data+bridge, B: timeline UI/gestures, C: playback+audio)
**Status:** Draft — awaiting user review

## Context

Phase 3 (single-track video open + render + scrub) is complete and the
`flutter run -d windows` build is green. Phase 4 replaces the
single-track data model with multi-track (video + audio) and wires
project state through the FFI bridge so a `Project` (rather than
just a media path) is the source of truth that the timeline, the
library panel, and the playback engine all read from.

This sub-project covers the **data layer only** — track types,
clip-level validation, bridge endpoints, Dart Riverpod state
mirror, and the trivial UI that lets the user add/remove tracks.
It does **not** include timeline gestures, drag-drop, trim, split,
the vsync playback loop, or audio rendering. Those are sub-projects
B and C.

## Decisions (locked)

1. **Single Track struct with `kind: TrackKind` field** (not
   sealed-class variants). Validated at `Track::add_clip` runtime.
2. **Rust owns the authoritative `Project` state.** Dart mirrors it
   in Riverpod. Every mutation goes Rust → returns the new
   `Project` → Dart assigns.
3. **Per-action bridge endpoints** (not a single
   `bridge_apply_edit(EditAction)`). Each mutation returns the new
   `Project` so the UI never holds a stale snapshot.

## 1. Rust data model

### `zentrix_core/src/engine/timeline.rs` (modified)

Add `TrackKind` enum:

```rust
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub enum TrackKind {
    Video,
    Audio,
}
```

Extend `Track`:

```rust
pub struct Track {
    pub id: Uuid,
    pub name: String,
    pub kind: TrackKind,
    pub clips: Vec<Clip>,
}
```

New methods on `Track`:

```rust
impl Track {
    pub fn new(name: impl Into<String>, kind: TrackKind) -> Self;
    /// Reject if `clip`'s inferred source-kind doesn't match `self.kind`.
    /// Inference = file extension on `clip.source_path` (`.mp4`/`.mov`/`.avi`
    /// for video, `.mp3`/`.wav`/`.flac` for audio). Unknown extension → ok,
    /// defer decision to render time. Caller responsibility to also check
    /// for clip overlap before calling this.
    pub fn add_clip(&mut self, clip: Clip) -> Result<(), TrackError>;
    pub fn remove_clip(&mut self, clip_id: Uuid) -> Result<(), TrackError>;
    pub fn update_clip(&mut self, clip_id: Uuid, new: Clip)
        -> Result<(), TrackError>;
}
```

`TrackError { WrongKind, NoSuchClip, Overlap }` — used by the bridge
to surface validation errors.

`Clip` is unchanged. Type constraint lives on the track side, not on
the clip.

`Project::with_single_video_track()` already exists and is the
default singleton state. No change.

### `zentrix_core/src/engine/mod.rs`

Re-export `TrackKind`, `TrackError` alongside existing `Engine`,
`EngineError`, `Clip`, `Project`, `ProjectSettings`, `Track`.

## 2. Bridge surface

### `zentrix_core/src/bridge/project.rs` (NEW)

Sibling of `transport.rs`. Owns:

```rust
use std::sync::{Mutex, OnceLock};
use crate::engine::{Project, Track, TrackKind, Clip};
use uuid::Uuid;

static PROJECT: OnceLock<Mutex<Project>> = OnceLock::new();

fn project() -> &'static Mutex<Project> {
    PROJECT.get_or_init(|| Mutex::new(Project::with_single_video_track()))
}
```

Endpoints:

```rust
pub fn bridge_get_project()
    -> Result<Project, BridgeError>;       // clone + return

pub fn bridge_add_track(
    kind: TrackKind,
    name: String,
) -> Result<Project, BridgeError>;
    // name == "" auto-generates "Video N" / "Audio N" (1-indexed
    // within the existing tracks of that kind).

pub fn bridge_remove_track(track_id: Uuid)
    -> Result<Project, BridgeError>;
    // Refuses if it would leave zero Video tracks (the timeline
    // always has at least one video surface).

pub fn bridge_add_clip(
    track_id: Uuid,
    clip: Clip,
) -> Result<Project, BridgeError>;
    // Refuses if track missing, kind mismatch, or new clip's
    // [timeline_start_ms, timeline_start_ms + duration_ms]
    // overlaps any existing clip on the same track.

pub fn bridge_remove_clip(
    track_id: Uuid,
    clip_id: Uuid,
) -> Result<Project, BridgeError>;

pub fn bridge_update_clip(
    track_id: Uuid,
    clip_id: Uuid,
    clip: Clip,
) -> Result<Project, BridgeError>;
    // Replace in place. Sub-project B uses this for trim / move.
```

All endpoints return the **new** `Project` (cheap clone: Uuid +
strings + small Vec). This keeps the Dart side simple — assign
the returned value to `state.project`, no merge logic.

`BridgeError` gains a new variant `Validation(String)` for the
user-facing messages ("Audio track cannot hold a video clip",
"Clip overlaps existing clip at 1.5s–3.2s", etc.).

### `zentrix_core/src/bridge/mod.rs` (modified)

Add `pub mod project;` and re-export `BridgeError` is unchanged.

### Tests

`zentrix_core/tests/project_bridge.rs` (NEW) — 7 tests:

1. `get_project_returns_default_with_one_video_track`
2. `add_track_video_then_audio_appends_both`
3. `add_track_with_blank_name_autogenerates`
4. `remove_last_video_track_rejected`
5. `remove_nonexistent_track_rejected`
6. `add_clip_to_wrong_track_rejected` (video clip → audio track)
7. `add_clip_overlapping_existing_rejected`
8. `add_clip_at_non_overlapping_position_ok`
9. `remove_clip_drops_it_from_track`
10. `update_clip_replaces_in_place`

Mock default — no FFmpeg/wgpu needed.

## 3. Dart side

### `zentrix_ui/lib/src/state/project_state.dart` (NEW)

Hand-rolled immutable classes matching the Rust model. Will be
overwritten by `flutter_rust_bridge_codegen generate` later; until
then they let `flutter run -d windows` build.

```dart
enum TrackKind { video, audio }

@immutable
class Clip {
  final String id;
  final String sourcePath;
  final int startInSourceMs;
  final int timelineStartMs;
  final int durationMs;
  final String trackId;
  const Clip({...});
  Clip copyWith({...});
  // == / hashCode on all fields.
}

@immutable
class Track {
  final String id;
  final String name;
  final TrackKind kind;
  final List<Clip> clips;
  const Track({...});
  Track copyWith({...});
}

@immutable
class Project {
  final ProjectSettings settings;
  final List<Track> tracks;
  const Project({...});
  Project copyWith({...});
}

@immutable
class ProjectSettings {
  final int width;
  final int height;
  final double fps;
  // 1920×1080×30 default.
}
```

UUIDs are `String` on the Dart side (no `uuid` package — just
hex strings). Rust sends 36-char hyphenated form.

### `zentrix_ui/lib/src/bridge/bridge.dart` (modified)

Add 6 hand-rolled stubs:

```dart
Future<ProjectDto> bridgeGetProject() async { ... }
Future<ProjectDto> bridgeAddTrack({required TrackKindDto kind, required String name}) async { ... }
Future<ProjectDto> bridgeRemoveTrack({required String trackId}) async { ... }
Future<ProjectDto> bridgeAddClip({required String trackId, required ClipDto clip}) async { ... }
Future<ProjectDto> bridgeRemoveClip({required String trackId, required String clipId}) async { ... }
Future<ProjectDto> bridgeUpdateClip({required String trackId, required String clipId, required ClipDto clip}) async { ... }
```

Each is `Isolate.run` wrapped. When the native library is missing,
stub returns a hard-coded `Project` with one default Video track
"Video 1" so the Windows proxy keeps working. `TrackKindDto` is
an `int` (`0 = video, 1 = audio`) under the hood; the public
method takes a Dart `TrackKind` and converts.

### `zentrix_ui/lib/src/state/editor_state.dart` (modified)

Add to `EditorState`:

```dart
final Project project;
```

Add to `EditorNotifier`:

```dart
Future<void> addTrack(TrackKind kind, {String name = ''}) async {
  final updated = await rustLib.bridgeAddTrack(
    kind: _kindToDto(kind), name: name);
  state = state.copyWith(project: updated.toDomain());
}

Future<void> removeTrack(String trackId) async { ... }
Future<void> addClip(String trackId, Clip clip) async { ... }
Future<void> removeClip(String trackId, String clipId) async { ... }
Future<void> updateClip(String trackId, String clipId, Clip newClip) async { ... }
```

On `BridgeError` (from Rust validation): `debugPrint` and **do not
mutate state**. The UI then has a stale-but-valid snapshot, not
silent corruption.

### `zentrix_ui/lib/src/widgets/library_panel.dart` (modified)

Add 2 buttons below the existing track list:

- **+ Add Video Track**
- **+ Add Audio Track**

Each calls the corresponding `EditorNotifier.addTrack`. The track
list itself is now sourced from `project.tracks`, not a hard-coded
single entry. Tracks are displayed grouped by kind, Video first.

### `zentrix_ui/lib/src/widgets/timeline_panel.dart` (modified)

Render the timeline lanes from `project.tracks`. Phase 4A is
**read-only** here — no drag, no trim, no split. The widget shows
the clip blocks at their `timelineStartMs` / `durationMs` but
doesn't respond to gestures. Sub-project B replaces this body.

### `zentrix_ui/lib/src/screens/editor_shell_screen.dart` (modified)

`ref.listen(editorProvider, (prev, next) { /* placeholder */ })`
is wired in now so the listener pattern is in place for sub-project
B (which will use it to trigger Rust re-render on playhead change).

### Tests

`zentrix_ui/test/editor_state_test.dart` (extend existing) — 4
new tests:

1. `add_track_video_appends_to_project`
2. `add_track_audio_appends_to_project`
3. `remove_track_drops_from_project`
4. `add_clip_to_wrong_kind_rejected_does_not_mutate_state`

`zentrix_ui/test/project_state_test.dart` (NEW) — 3 tests for the
immutable class copyWith / equality contracts.

## Verification

```bash
# Rust
cd "D:/My Projects/Zentrix Studio"
cargo test -p zentrix_core

# Dart
cd zentrix_ui
flutter test
flutter run -d windows
```

All must be green. The Windows proxy must show the timeline panel
with 1 default Video track and the two "+ Add Track" buttons. Adding
a track visibly appends a lane; removing the last Video track
silently no-ops (debugPrint) and keeps the lane.

## Out of scope (deferred to sub-projects B and C)

- Drag/drop clip rearrangement
- Trim handles (left/right edge drag)
- Split at playhead
- Zoom (timeline scale)
- Snap-to-grid / snap-to-clip
- Multi-clip selection
- vsync-driven playback loop
- Audio decode + A/V sync
- Undo/redo

## Files

**New (Rust):**
- `zentrix_core/src/bridge/project.rs`
- `zentrix_core/tests/project_bridge.rs`

**Modified (Rust):**
- `zentrix_core/src/engine/timeline.rs` (add `TrackKind`, extend `Track`)
- `zentrix_core/src/engine/mod.rs` (re-exports)
- `zentrix_core/src/bridge/mod.rs` (`pub mod project;`)
- `zentrix_core/src/lib.rs` (re-export `TrackKind`, `TrackError`)

**New (Dart):**
- `zentrix_ui/lib/src/state/project_state.dart`
- `zentrix_ui/test/project_state_test.dart`

**Modified (Dart):**
- `zentrix_ui/lib/src/bridge/bridge.dart` (6 hand-rolled stubs)
- `zentrix_ui/lib/src/state/editor_state.dart` (project + 5 mutation methods)
- `zentrix_ui/lib/src/widgets/library_panel.dart` (Add Track buttons)
- `zentrix_ui/lib/src/widgets/timeline_panel.dart` (read-only render)
- `zentrix_ui/lib/src/screens/editor_shell_screen.dart` (ref.listen)
- `zentrix_ui/test/editor_state_test.dart` (4 new tests)

**Docs:**
- `CLAUDE.md` — §10 "Phase 4A Complete" + §11 "Next Steps — Phase 4B: Timeline UI & Gestures"

## Known limitations

- File-extension sniffing for kind-match is fragile (`.mp4` with
  audio-only stream still passes the video check). Phase 5+ should
  use proper codec probing. For Phase 4A the heuristic is enough
  to keep the data model honest in common cases.
- No persistence — the in-memory `PROJECT` Mutex is lost when the
  Rust process exits. Save/load is a later phase.
- The Flutter proxy stubs return a hard-coded project regardless
  of the actual Rust state. After codegen runs, the stubs are
  replaced with the real FFI.
