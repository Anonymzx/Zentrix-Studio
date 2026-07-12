//! Video decoder.
//!
//! Two implementations live behind a single trait so callers don't
//! have to know which one is in use:
//!
//! - **`MockDecoder`** (default, no native deps) — procedural
//!   moving gradient. Used so a fresh clone of the project
//!   compiles and runs the preview on any host, including the
//!   Windows UI-proxy build.
//! - **`FfmpegDecoder`** (behind `media` feature) — wraps
//!   `ffmpeg_next`. Phase-3 stub; the real impl lands once
//!   FFmpeg dev headers are available on the target build host.
//!
//! The `Decoder` enum is the single point the rest of the crate
//! talks to. The constructor picks the impl at runtime so a
//! missing FFmpeg gracefully degrades to Mock.

use std::path::Path;
use thiserror::Error;

pub mod ffmpeg;
pub mod mock;

pub use ffmpeg::FfmpegDecoder;
pub use mock::MockDecoder;

/// Pixel formats the decoder can emit. The renderer expects one of
/// these; the bridge re-encodes to RGBA8 for the Flutter `Texture`.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PixelFormat {
    Rgba8,
    Bgra8,
}

/// One decoded video frame. `data` is row-major, no padding, in
/// the format named by `format`. The renderer must reject sizes
/// that don't match the project settings.
#[derive(Debug, Clone)]
pub struct VideoFrame {
    pub width: u32,
    pub height: u32,
    pub format: PixelFormat,
    pub pts_ms: u64,
    pub data: Vec<u8>,
}

#[derive(Debug, Error)]
pub enum VideoFrameError {
    #[error("decoder not yet implemented for this source")]
    Unimplemented,
    #[error("io error: {0}")]
    Io(String),
    #[error("unsupported codec: {0}")]
    UnsupportedCodec(String),
    #[error("seek failed: {0}")]
    Seek(String),
}

/// Trait implemented by every decoder. Kept tiny on purpose —
/// every method has a single purpose and no hidden state.
pub trait VideoDecoder {
    /// Open `path` and prepare to read frames. Phase 3 stubs both
    /// impls; the mock accepts any path (it's synthetic), the
    /// ffmpeg one errors until the real wiring lands.
    fn open(path: &Path) -> Result<Self, VideoFrameError>
    where
        Self: Sized;

    /// Produce a frame at `time_ms`. The mock is pure; ffmpeg
    /// will seek and decode.
    fn frame_at(&self, time_ms: u64) -> Result<VideoFrame, VideoFrameError>;

    /// Source framerate. The bridge uses this to throttle
    /// `frame_at` calls during playback.
    fn fps(&self) -> f32;

    /// `true` for the procedural mock, `false` for FFmpeg. The
    /// bridge exposes this so the UI can show a "MOCK" badge.
    fn is_mock(&self) -> bool;
}

/// The dispatcher. Constructed once by `Engine::new_decoder`,
/// then handed to the playback loop as a `&dyn VideoDecoder`
/// trait object. New impls add an enum variant here and a branch
/// in `from_path` — no other call site changes.
pub enum Decoder {
    Mock(MockDecoder),
    Ffmpeg(FfmpegDecoder),
}

impl Decoder {
    /// Pick the best available impl for `path`. Tries FFmpeg
    /// first if the `media` feature is on, otherwise falls back to
    /// the mock so the bridge never errors out on a fresh clone.
    pub fn from_path(path: &Path) -> Self {
        // The ffmpeg impl is feature-gated. With default features
        // we always get the mock. On a Linux host with
        // `--features full` this branch will try FFmpeg first and
        // fall back if open() errors.
        #[cfg(feature = "media")]
        {
            if let Ok(d) = FfmpegDecoder::open(path) {
                return Decoder::Ffmpeg(d);
            }
            // FFmpeg init failed — fall through to mock so the
            // UI keeps working.
        }
        let _ = path; // silence unused-warning when media is off
        Decoder::Mock(MockDecoder::new(path.display().to_string()))
    }

    pub fn frame_at(&self, time_ms: u64) -> Result<VideoFrame, VideoFrameError> {
        match self {
            Decoder::Mock(d) => d.frame_at(time_ms),
            Decoder::Ffmpeg(d) => d.frame_at(time_ms),
        }
    }

    pub fn fps(&self) -> f32 {
        match self {
            Decoder::Mock(d) => d.fps(),
            Decoder::Ffmpeg(d) => d.fps(),
        }
    }

    pub fn is_mock(&self) -> bool {
        match self {
            Decoder::Mock(_) => true,
            Decoder::Ffmpeg(_) => false,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn dispatcher_picks_mock_by_default() {
        // The default build (no `media` feature) must always
        // produce a working decoder so the bridge and UI tests
        // pass on a clean clone.
        let d = Decoder::from_path(Path::new("anything.mp4"));
        assert!(d.is_mock());
        assert!(d.frame_at(0).is_ok());
    }
}
