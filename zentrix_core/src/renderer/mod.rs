//! GPU renderer.
//!
//! Two implementations live behind a single trait:
//!
//! - **`MockRenderer`** (default) — pure-Rust, no native deps.
//!   Tints the decoded frame and ships the bytes onward.
//! - **`WgpuRenderer`** (behind `gpu` feature) — wraps `wgpu`
//!   22.x. Phase-3 stub.
//!
//! The `RendererKind` enum is the single point the rest of the
//! crate talks to.

use crate::decoder::VideoFrame;
use thiserror::Error;

pub mod mock;
pub mod wgpu;

pub use mock::MockRenderer;
pub use wgpu::WgpuRenderer;

#[derive(Debug, Error)]
pub enum RendererError {
    #[error("renderer not yet implemented (Phase 3 stub)")]
    Unimplemented,
    #[error("no suitable GPU adapter found")]
    NoAdapter,
    #[error("frame size mismatch: expected {expected}, got {actual}")]
    SizeMismatch { expected: u32, actual: u32 },
    #[error("io error: {0}")]
    Io(String),
}

/// The output of `Renderer::render`. Always RGBA8, always
/// row-major, no padding. The bridge marshals `rgba` as a
/// `Uint8List` and the Flutter `Image.memory` decoder takes it
/// from there.
///
/// In Phase 4 this type gains extra fields (effect parameters,
/// alpha mask) without breaking the existing fields — additive
/// change only.
#[derive(Debug, Clone)]
pub struct RenderedFrame {
    pub width: u32,
    pub height: u32,
    pub pts_ms: u64,
    pub rgba: Vec<u8>,
}

pub trait Renderer {
    /// Take a decoded `VideoFrame` and produce a renderable
    /// `RenderedFrame`. Implementations may add effect passes,
    /// colour-space conversion, or scaling here. Phase 3 does
    /// none of that.
    fn render(&self, frame: &VideoFrame) -> Result<RenderedFrame, RendererError>;

    /// `true` for the procedural mock, `false` for the wgpu
    /// impl. The bridge exposes this so the UI can show a
    /// "MOCK" badge.
    fn is_mock(&self) -> bool;
}

/// The dispatcher. Constructed once by `Engine::new_renderer`,
/// then used as `&dyn Renderer` from the playback loop. New
/// impls add an enum variant + a `from_env` branch.
pub enum RendererKind {
    Mock(MockRenderer),
    Wgpu(WgpuRenderer),
}

impl RendererKind {
    /// Pick the best available impl. With default features
    /// (no `gpu`) the mock is the only option. With `--features
    /// full` we try wgpu first and fall back on error so the
    /// bridge still works on hosts without a GPU.
    pub fn from_env() -> Self {
        // wgpu's API is async; in Phase 3 the real impl is a
        // stub that always errors, so we don't need a runtime
        // here. When the real wiring lands, this branch will
        // spawn a one-shot tokio runtime to await the
        // constructor.
        #[cfg(feature = "gpu")]
        {
            // Placeholder: keep the mock for now. The real
            // path lands behind `// TODO: Fix on Linux
            // target` together with the wgpu 22 migration.
            // Until then we never call the wgpu constructor.
        }
        RendererKind::Mock(MockRenderer::new())
    }

    pub fn render(&self, frame: &VideoFrame) -> Result<RenderedFrame, RendererError> {
        match self {
            RendererKind::Mock(r) => r.render(frame),
            RendererKind::Wgpu(r) => r.render(frame),
        }
    }

    pub fn is_mock(&self) -> bool {
        match self {
            RendererKind::Mock(_) => true,
            RendererKind::Wgpu(_) => false,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::decoder::{PixelFormat, VideoFrame};

    fn black_frame() -> VideoFrame {
        VideoFrame {
            width: 16, height: 16, format: PixelFormat::Rgba8,
            pts_ms: 0, data: vec![0u8; 16 * 16 * 4],
        }
    }

    #[test]
    fn default_renderer_is_mock() {
        // The default build (no `gpu` feature) must always pick
        // the mock so the bridge and UI tests pass on a clean
        // clone.
        let r = RendererKind::from_env();
        assert!(r.is_mock());
        assert!(r.render(&black_frame()).is_ok());
    }
}
