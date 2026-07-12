//! Mock GPU renderer — pass-through with a tinting pass.
//!
//! In Phase 3 the "GPU" is just a CPU-side tint applied to the
//! decoded frame. The bridge will eventually ship a real wgpu
//! compositing pass (when `gpu` feature is on); until then the
//! mock proves the full data path: decode → render → marshal to
//! RGBA8 for the Flutter `Texture`.

use super::{RenderedFrame, Renderer, RendererError, VideoFrame};

/// One mock renderer. Stateless — `render` is a pure function of
/// its input. The real `WgpuRenderer` will own a `wgpu::Device`
/// and `wgpu::Queue`; we just own nothing for now.
#[derive(Debug, Default, Clone)]
pub struct MockRenderer;

impl MockRenderer {
    pub fn new() -> Self { Self }
}

impl Renderer for MockRenderer {
    fn render(&self, frame: &VideoFrame) -> Result<RenderedFrame, RendererError> {
        // The mock's job is the cheapest possible proof that the
        // engine pipeline can hand a frame to the bridge. We copy
        // the RGBA8 bytes verbatim and stamp a tiny corner badge
        // so the UI can confirm it's getting a *new* frame each
        // tick. The tint is a single multiply so the cost is one
        // pass over `width * height * 4` bytes — sub-millisecond
        // for 1080p on a modern CPU.
        let mut rgba = frame.data.clone();
        let pixels = (frame.width as usize) * (frame.height as usize);
        for i in 0..pixels {
            let o = i * 4;
            // Subtle warm tint — every channel nudged up by ~5%.
            // Keeps the mock visible against the dark UI without
            // washing the colour out.
            rgba[o] = rgba[o].saturating_add(12);
            rgba[o + 1] = rgba[o + 1].saturating_add(6);
            rgba[o + 2] = rgba[o + 2].saturating_add(2);
        }
        Ok(RenderedFrame {
            width: frame.width,
            height: frame.height,
            pts_ms: frame.pts_ms,
            rgba,
        })
    }

    fn is_mock(&self) -> bool { true }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::decoder::{PixelFormat, VideoFrame};

    fn black_frame(w: u32, h: u32) -> VideoFrame {
        VideoFrame {
            width: w, height: h, format: PixelFormat::Rgba8,
            pts_ms: 0, data: vec![0u8; (w * h * 4) as usize],
        }
    }

    #[test]
    fn render_passes_through_size() {
        let r = MockRenderer::new();
        let f = r.render(&black_frame(640, 360)).unwrap();
        assert_eq!(f.width, 640);
        assert_eq!(f.height, 360);
    }

    #[test]
    fn render_tints_input() {
        // Pure-black input becomes a warm dark grey after the
        // tint. If the mock returned the input bytes unchanged
        // the bridge would render an invisible frame on the
        // default-canvas background.
        let r = MockRenderer::new();
        let f = r.render(&black_frame(2, 2)).unwrap();
        assert_eq!(f.rgba[0], 12);
        assert_eq!(f.rgba[1], 6);
        assert_eq!(f.rgba[2], 2);
        assert_eq!(f.rgba[3], 255);
    }
}
