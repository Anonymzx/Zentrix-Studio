//! FFmpeg-backed video decoder.
//!
//! Compiled only when the `media` feature is enabled. The
//! implementation is a *stub* in Phase 3: it proves the wiring
//! (feature flag, error types, `VideoFrame` shape) and returns
//! `Unimplemented` for actual decode/seek. Wiring the real
//! `ffmpeg_next` calls lands behind a `// TODO: Fix on Linux
//! target` once FFmpeg dev headers are available on the build
//! host.
//!
//! Per the master-prompt hard rule (Windows host, Linux/Android
//! targets), we do **not** debug FFmpeg linker errors here.

use super::{PixelFormat, VideoDecoder, VideoFrame, VideoFrameError};
use std::path::Path;

/// FFmpeg decoder. Holds the source path; in Phase 3 it has no
/// internal state because the real `ffmpeg_next::format::context`
/// is not yet plumbed in.
#[derive(Debug, Clone)]
pub struct FfmpegDecoder {
    pub path: String,
}

impl FfmpegDecoder {
    pub fn new(path: impl Into<String>) -> Self {
        Self { path: path.into() }
    }
}

impl VideoDecoder for FfmpegDecoder {
    fn open(_path: &Path) -> Result<Self, VideoFrameError>
    where
        Self: Sized,
    {
        // TODO: Fix on Linux target — wire ffmpeg_next::format::input
        // here. The Windows build must keep returning this error so
        // the dispatcher in `decoder::mod.rs` falls back to Mock.
        Err(VideoFrameError::Unimplemented)
    }

    fn frame_at(&self, _time_ms: u64) -> Result<VideoFrame, VideoFrameError> {
        Err(VideoFrameError::Unimplemented)
    }

    fn fps(&self) -> f32 { 30.0 }

    fn is_mock(&self) -> bool { false }
}

/// Reports whether the FFmpeg-backed decoder is available. Always
/// `false` in Phase 3 — used by the UI to show a "mock" badge.
pub fn ffmpeg_available() -> bool { false }
