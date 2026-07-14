//! Timeline data model.
//!
//! These types are the canonical Rust representation of a Zentrix
//! project. They are serialised to JSON inside the `.zentrix` zip
//! archive, mirrored to the Dart side by `flutter_rust_bridge` codegen
//! (via `bridge::timeline`), and rendered by the engine.
//!
//! The model is deliberately flat: `Project` owns a list of `Track`,
//! each `Track` owns a list of `Clip`. We do not yet model
//! transitions or effects — those land in Phase 4. The IDs are
//! `uuid::Uuid` so the Dart side and the engine agree on identity
//! without coordinating integer allocation.
//!
//! All time fields are `u64` milliseconds to keep the API simple and
//! overflow-resistant for the foreseeable future (u64 ms = ~584
//! million years).

use serde::{Deserialize, Serialize};
use uuid::Uuid;

/// Render-target dimensions and framerate. Every project has exactly
/// one. Multi-output projects are out of scope for Phase 3.
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct ProjectSettings {
    pub width: u32,
    pub height: u32,
    pub fps: f32,
}

impl Default for ProjectSettings {
    fn default() -> Self {
        // 1080p30 is the universal denominator for desktop video
        // editing. Mobile is added in Phase 4 when we let users
        // pick a preset.
        Self { width: 1920, height: 1080, fps: 30.0 }
    }
}

/// One placed clip on a track. References a source by `source_path`
/// and pins a window into the source via `start_in_source_ms` /
/// `duration_ms`. Its position on the timeline is `timeline_start_ms`.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Clip {
    pub id: Uuid,
    pub source_path: String,
    pub start_in_source_ms: u64,
    pub timeline_start_ms: u64,
    pub duration_ms: u64,
    pub track_id: Uuid,
}

/// A horizontal lane in the timeline. Holds an ordered list of
/// `Clip`s. Tracks do not own transitions in Phase 3; that lands
/// in Phase 4 with the multi-track mixing pass.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Track {
    pub id: Uuid,
    pub name: String,
    pub clips: Vec<Clip>,
}

impl Track {
    /// True if `[timeline_start_ms, timeline_start_ms + duration_ms)`
    /// intersects the half-open interval `[range_start_ms,
    /// range_end_ms)`. Used by the playback scheduler to find
    /// clips that need decoding for a given playhead range.
    pub fn clip_overlaps_range(
        &self,
        timeline_start_ms: u64,
        duration_ms: u64,
        range_start_ms: u64,
        range_end_ms: u64,
    ) -> bool {
        let clip_end = timeline_start_ms.saturating_add(duration_ms);
        timeline_start_ms < range_end_ms && clip_end > range_start_ms
    }
}

/// The root project document. Serialised to `project.json` inside
/// the `.zentrix` zip.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Project {
    pub settings: ProjectSettings,
    pub tracks: Vec<Track>,
}

impl Default for Project {
    fn default() -> Self {
        Self { settings: ProjectSettings::default(), tracks: Vec::new() }
    }
}

impl Project {
    /// Creates a project with one empty video track. Useful as a
    /// starting point when the user hits "New Project".
    pub fn with_single_video_track() -> Self {
        let track_id = Uuid::new_v4();
        Self {
            settings: ProjectSettings::default(),
            tracks: vec![Track {
                id: track_id,
                name: "Video 1".to_string(),
                clips: Vec::new(),
            }],
        }
    }

    /// Total duration of the longest track in milliseconds. Returns
    /// 0 for an empty project. The UI uses this to size the
    /// timeline ruler.
    pub fn total_duration_ms(&self) -> u64 {
        self.tracks
            .iter()
            .flat_map(|t| t.clips.iter())
            .map(|c| c.timeline_start_ms.saturating_add(c.duration_ms))
            .max()
            .unwrap_or(0)
    }
}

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

#[cfg(test)]
mod tests {
    use super::*;

    fn sample_clip(track_id: Uuid) -> Clip {
        Clip {
            id: Uuid::new_v4(),
            source_path: "clip.mp4".into(),
            start_in_source_ms: 0,
            timeline_start_ms: 0,
            duration_ms: 5_000,
            track_id,
        }
    }

    #[test]
    fn project_serialises_to_json_and_back() {
        // The .zentrix format round-trips through serde. If this
        // fails the bridge's deserialise call on the Dart side
        // will also fail.
        let mut project = Project::with_single_video_track();
        let track_id = project.tracks[0].id;
        project.tracks[0].clips.push(sample_clip(track_id));

        let json = serde_json::to_string(&project).unwrap();
        let back: Project = serde_json::from_str(&json).unwrap();
        assert_eq!(project, back);
    }

    #[test]
    fn total_duration_is_max_clip_end() {
        // 0..5000 and 3000..8000 → max end is 8000.
        let mut project = Project::with_single_video_track();
        let track_id = project.tracks[0].id;
        project.tracks[0].clips.push(sample_clip(track_id));
        project.tracks[0].clips.push(Clip {
            id: Uuid::new_v4(),
            source_path: "b.mp4".into(),
            start_in_source_ms: 0,
            timeline_start_ms: 3_000,
            duration_ms: 5_000,
            track_id,
        });
        assert_eq!(project.total_duration_ms(), 8_000);
    }

    #[test]
    fn empty_project_has_zero_duration() {
        let project = Project::default();
        assert_eq!(project.total_duration_ms(), 0);
    }

    #[test]
    fn overlap_detects_intersection() {
        let track = Track { id: Uuid::new_v4(), name: "t".into(), clips: vec![] };
        // [100, 200) overlaps [150, 250) → true
        assert!(track.clip_overlaps_range(100, 100, 150, 250));
        // [100, 200) does NOT overlap [200, 300) — half-open
        assert!(!track.clip_overlaps_range(100, 100, 200, 300));
        // [100, 200) does NOT overlap [0, 100) — half-open
        assert!(!track.clip_overlaps_range(100, 100, 0, 100));
    }
}
