//! Playback engine.
//!
//! Owns the decoder, the renderer, and the current `Project`.
//! Exposes the per-frame tick that drives the preview surface:
//! the bridge calls `engine.render_at(time_ms)` and gets a
//! `RenderedFrame` back synchronously.
//!
//! Phase 3 keeps the engine strictly synchronous. A real
//! playback loop (tokio task at vsync, frame-pacing, audio
//! sync) lands in Phase 4. For now the engine is just a thin
//! coordinator between [`crate::decoder::Decoder`] and
//! [`crate::renderer::RendererKind`].

use std::path::Path;
use thiserror::Error;

use crate::decoder::{Decoder, VideoFrame, VideoFrameError};
use crate::renderer::{RenderedFrame, RendererError, RendererKind};

use super::timeline::Project;

#[derive(Debug, Error)]
pub enum EngineError {
    #[error("no media is open — call `open_media` first")]
    NoMedia,
    #[error("decoder error: {0}")]
    Decoder(#[from] VideoFrameError),
    #[error("renderer error: {0}")]
    Renderer(#[from] RendererError),
}

/// The playback engine. Constructed with `Engine::new`, then
/// handed media to decode via `open_media`. The bridge holds
/// the only `Engine` instance.
pub struct Engine {
    project: Project,
    decoder: Option<Decoder>,
    renderer: RendererKind,
    current_path: Option<String>,
}

impl std::fmt::Debug for Engine {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("Engine")
            .field("project", &self.project)
            .field("decoder_is_some", &self.decoder.is_some())
            .field("renderer_is_mock", &self.renderer.is_mock())
            .field("current_path", &self.current_path)
            .finish()
    }
}

impl Default for Engine {
    fn default() -> Self { Self::new() }
}

impl Engine {
    /// Construct an engine with an empty project and the
    /// best-available renderer.
    pub fn new() -> Self {
        Self {
            project: Project::with_single_video_track(),
            decoder: None,
            renderer: RendererKind::from_env(),
            current_path: None,
        }
    }

    /// Open a media file. The decoder picks the best impl
    /// (FFmpeg if available, otherwise the mock). The path is
    /// stored so the UI can echo it back in the timeline.
    pub fn open_media(&mut self, path: &Path) -> Result<(), EngineError> {
        let dec = Decoder::from_path(path);
        self.current_path = Some(path.display().to_string());
        self.decoder = Some(dec);
        Ok(())
    }

    /// Close any open media. The engine stays valid; the next
    /// `render_at` will fail with `NoMedia` until `open_media`
    /// is called again.
    pub fn close_media(&mut self) {
        self.decoder = None;
        self.current_path = None;
    }

    /// True iff a media file is currently open.
    pub fn has_media(&self) -> bool { self.decoder.is_some() }

    /// True iff the engine is using the procedural mock
    /// (always true in Phase 3 on a Windows build).
    pub fn is_mock(&self) -> bool {
        self.renderer.is_mock()
            || self.decoder.as_ref().map_or(true, |d| d.is_mock())
    }

    /// The current source path, if any.
    pub fn current_path(&self) -> Option<&str> {
        self.current_path.as_deref()
    }

    /// Produce a frame at `time_ms`. The single hot path the
    /// bridge calls for both the live preview and the
    /// scrubber. Returns `NoMedia` if no media is open.
    pub fn render_at(&self, time_ms: u64) -> Result<RenderedFrame, EngineError> {
        let decoder = self.decoder.as_ref().ok_or(EngineError::NoMedia)?;
        let frame: VideoFrame = decoder.frame_at(time_ms)?;
        let rendered = self.renderer.render(&frame)?;
        Ok(rendered)
    }

    /// Read-only access to the project. Used by the bridge to
    /// serialise it for save/load.
    pub fn project(&self) -> &Project { &self.project }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn engine_constructs_in_phase_3() {
        // Smoke: the engine object must be creatable so the
        // bridge can hold an instance.
        let engine = Engine::new();
        assert!(!engine.has_media());
        assert!(engine.is_mock());
    }

    #[test]
    fn render_without_media_errors() {
        // The bridge surfaces this as a Dart exception. The
        // default mock produces visible frames only after
        // `open_media` is called.
        let engine = Engine::new();
        let err = engine.render_at(0).unwrap_err();
        assert!(matches!(err, EngineError::NoMedia));
    }

    #[test]
    fn open_and_render_with_mock() {
        // With the default features the mock decoder is
        // always selected, so a render_at call after
        // open_media must succeed and return a frame.
        let mut engine = Engine::new();
        engine.open_media(Path::new("anything.mp4")).unwrap();
        let frame = engine.render_at(0).unwrap();
        assert!(frame.width > 0);
        assert!(frame.height > 0);
        assert_eq!(frame.rgba.len(), (frame.width * frame.height * 4) as usize);
    }
}
