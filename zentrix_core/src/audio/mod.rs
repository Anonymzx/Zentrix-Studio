//! Audio mixing engine, built on `cpal` for I/O and `rubato` for
//! resampling.
//!
//! In Phase 1 this module is a stub. In Phase 3 it will:
//!   - open the default output device via `cpal`,
//!   - mix N audio tracks with per-clip volume / pan / fade,
//!   - resample each track to a common sample rate on the fly,
//!   - keep playback synchronised with the video clock.

use thiserror::Error;

#[derive(Debug, Error)]
pub enum AudioError {
    #[error("audio engine not yet implemented (Phase 1 stub)")]
    Unimplemented,
}

/// The audio mixer. Phase 1: stub.
#[derive(Debug, Default)]
pub struct AudioMixer;

impl AudioMixer {
    pub fn new() -> Result<Self, AudioError> {
        Ok(Self)
    }
}
