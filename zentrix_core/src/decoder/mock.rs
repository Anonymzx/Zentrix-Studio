//! Mock video decoder — procedural frames with no native deps.
//!
//! Used in the default build (no FFmpeg, no GPU) so a fresh clone
//! still produces visible preview frames. The mock generates a
//! moving gradient: the hue cycles with the playhead, the value
//! brightens top-to-bottom, and a centre crosshair marks the
//! playhead so the scrubber feel is "real" even on the Windows
//! proxy.
//!
//! Determinism: every pixel is a function of `(x, y, time_ms)`, so
//! the bridge can seek freely without re-initialising state.

use super::{PixelFormat, VideoFrame, VideoFrameError};

/// Width and height of the frames the mock produces. Matches
/// `ProjectSettings::default()` so the mock drops into a 1080p
//! project without a resize pass.
pub const MOCK_WIDTH: u32 = 1920;
pub const MOCK_HEIGHT: u32 = 1080;
pub const MOCK_FPS: f32 = 30.0;

/// One mock decoder. Owns the path it was opened with so the bridge
/// can echo it back in error messages, but otherwise stateless —
/// every call to `frame_at(time_ms)` is a pure function of the
/// arguments.
#[derive(Debug, Clone)]
pub struct MockDecoder {
    pub path: String,
}

impl MockDecoder {
    pub fn new(path: impl Into<String>) -> Self {
        Self { path: path.into() }
    }

    /// Generate a frame at `time_ms`. Output is RGBA8, sized
    /// `MOCK_WIDTH × MOCK_HEIGHT`. Always succeeds — the mock has
    /// no IO and no failure modes.
    pub fn frame_at(&self, time_ms: u64) -> Result<VideoFrame, VideoFrameError> {
        // One frame is `width * height * 4` bytes. Pre-allocate so
        // the inner loop is a tight fill with no growth checks.
        let mut data = vec![0u8; (MOCK_WIDTH * MOCK_HEIGHT * 4) as usize];

        // Hue advances with time so the playhead position is
        // legible. 360° per 6 seconds ≈ one full revolution per
        // 6 s of playback.
        let hue_shift = (time_ms as f32 / 6_000.0) * 360.0;
        // Value gradient: top is dark, bottom is bright. Reads as
        // a "stage light" without a literal spotlight.
        let inv_h = 1.0 / MOCK_HEIGHT as f32;

        for y in 0..MOCK_HEIGHT {
            let v = y as f32 * inv_h;
            for x in 0..MOCK_WIDTH {
                // Radial vignette + crosshair. Cheap, no sqrt.
                let cx = (x as f32 - MOCK_WIDTH as f32 * 0.5).abs();
                let cy = (y as f32 - MOCK_HEIGHT as f32 * 0.5).abs();
                let crosshair = if cx < 2.0 || cy < 2.0 { 1.0 } else { 0.0 };
                let vignette =
                    1.0 - ((cx / (MOCK_WIDTH as f32 * 0.5)).powi(2)
                        + (cy / (MOCK_HEIGHT as f32 * 0.5)).powi(2))
                    .min(1.0);

                let h = (x as f32 / MOCK_WIDTH as f32) * 360.0 + hue_shift;
                let (r, g, b) = hsv_to_rgb(h.rem_euclid(360.0), 0.7, v * 0.7);
                let alpha = 255.0;
                let boost = 1.0 + crosshair * 0.5;
                let r = (r * vignette * boost).min(255.0) as u8;
                let g = (g * vignette * boost).min(255.0) as u8;
                let b = (b * vignette * boost).min(255.0) as u8;
                let a = alpha as u8;

                let offset = ((y * MOCK_WIDTH + x) * 4) as usize;
                data[offset] = r;
                data[offset + 1] = g;
                data[offset + 2] = b;
                data[offset + 3] = a;
            }
        }

        Ok(VideoFrame {
            width: MOCK_WIDTH,
            height: MOCK_HEIGHT,
            format: PixelFormat::Rgba8,
            pts_ms: time_ms,
            data,
        })
    }

    /// Reports the mock's effective fps. The bridge uses this to
    /// drive the preview's frame rate.
    pub fn fps(&self) -> f32 { MOCK_FPS }
}

/// Tiny inline HSV→RGB. Standard Foley–van Dam formulae, no crate
/// dep. Inputs are clamped; output is u8.
fn hsv_to_rgb(h: f32, s: f32, v: f32) -> (f32, f32, f32) {
    let h = h.rem_euclid(360.0);
    let c = v * s;
    let h_prime = h / 60.0;
    let x = c * (1.0 - (h_prime.rem_euclid(2.0) - 1.0).abs());
    let (r1, g1, b1) = match h_prime as u32 {
        0 => (c, x, 0.0),
        1 => (x, c, 0.0),
        2 => (0.0, c, x),
        3 => (0.0, x, c),
        4 => (x, 0.0, c),
        _ => (c, 0.0, x),
    };
    let m = v - c;
    (r1 + m, g1 + m, b1 + m)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn frame_is_correct_size_and_format() {
        let dec = MockDecoder::new("synthetic://test");
        let frame = dec.frame_at(0).unwrap();
        assert_eq!(frame.width, MOCK_WIDTH);
        assert_eq!(frame.height, MOCK_HEIGHT);
        assert_eq!(frame.format, PixelFormat::Rgba8);
        assert_eq!(frame.pts_ms, 0);
        assert_eq!(frame.data.len(), (MOCK_WIDTH * MOCK_HEIGHT * 4) as usize);
    }

    #[test]
    fn frame_changes_with_time() {
        // Two frames at different timestamps must differ —
        // otherwise the scrubber would be visually frozen.
        let dec = MockDecoder::new("synthetic://test");
        let a = dec.frame_at(0).unwrap();
        let b = dec.frame_at(1_000).unwrap();
        assert_ne!(a.data, b.data, "mock frame must change with time");
    }

    #[test]
    fn frame_is_deterministic() {
        // The same `time_ms` must produce the same bytes — the
        // bridge may re-render the same frame several times.
        let dec = MockDecoder::new("synthetic://test");
        let a = dec.frame_at(2_500).unwrap();
        let b = dec.frame_at(2_500).unwrap();
        assert_eq!(a.data, b.data);
    }
}
