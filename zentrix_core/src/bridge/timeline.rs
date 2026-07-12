//! Bridge-side re-export of the timeline model.
//!
//! `flutter_rust_bridge` codegen scans the `crate::bridge`
//! tree, so every type the UI sees must be reachable from
//! here. We re-export the engine's timeline types unchanged
//! — they already have `#[derive(Serialize, Deserialize)]`
//! and the FRB derive macros are picked up from there.
//!
//! The Dart side will see a flat `Project` / `Track` / `Clip`
//! hierarchy. Until codegen runs, the hand-rolled stub in
//! `zentrix_ui/lib/src/bridge/bridge.dart` mirrors the same
//! shape with hard-coded values so the UI test surface
//! stays usable on a fresh clone.

pub use crate::engine::{Clip, Project, ProjectSettings, Track};

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn timeline_types_re_exported() {
        // A trivial smoke test: the re-export must compile and
        // the types must remain usable from the bridge path.
        let _id: uuid::Uuid = Project::with_single_video_track().tracks[0].id;
    }
}
