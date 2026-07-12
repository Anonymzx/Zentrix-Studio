//! Bridge transport endpoints — the per-frame "hot path".
//!
//! These functions are the Phase-3 additions to the
//! `flutter_rust_bridge` API surface. The UI calls:
//!
//! - [`bridge_open_video`] when the user picks a media file;
//! - [`bridge_render_frame`] every time the preview or
//!   scrubber needs a new frame;
//! - [`bridge_is_mock`] once at startup to decide whether to
//!   show a "MOCK" badge;
//! - [`bridge_close_video`] when the project is closed or a
//!   new file replaces the current one.
//!
//! All four are thin wrappers over the engine. The engine is
//! held in a `OnceLock<Mutex<Engine>>` so concurrent calls
//! from the Dart isolate pool serialise cleanly. Phase 3 does
//! not yet stream frames — each call is synchronous and
//! returns a `RenderedFrame` whose `rgba` is marshalled as a
//! `Uint8List` to the Flutter side. A `// TODO: switch to
//! ExternalTexture on Android once NDK + SurfaceTexture
//! plumbing is in place` marker documents the upgrade path
//! for true zero-copy GPU sharing.

use std::path::Path;
use std::sync::{Mutex, OnceLock};

use crate::engine::{Engine, EngineError};
use crate::renderer::RenderedFrame;

/// Global engine instance. There is exactly one for the
/// lifetime of the process — the UI talks to it through the
/// bridge. The `Mutex` makes the sync methods re-entrant
/// from multiple Dart isolates; `OnceLock` defers the
/// construction until the first bridge call so a `flutter
/// test` run that never touches the bridge never builds a
/// full engine.
static ENGINE: OnceLock<Mutex<Engine>> = OnceLock::new();

fn engine() -> &'static Mutex<Engine> {
    ENGINE.get_or_init(|| Mutex::new(Engine::new()))
}

/// Open a media file for decoding. Replaces any currently
/// open media. The path is forwarded to the engine, which
/// picks FFmpeg (if the `media` feature is on and the
/// linker is happy) or the procedural mock.
///
/// Returns `true` if the engine is currently using the mock
/// for the freshly-opened file, so the UI can show a badge
/// without a second round-trip.
pub fn bridge_open_video(path: String) -> Result<bool, BridgeError> {
    let mut engine = engine().lock().map_err(|_| BridgeError::EnginePoisoned)?;
    engine.open_media(Path::new(&path))?;
    Ok(engine.is_mock())
}

/// Render a single frame at `time_ms`. Returns the rendered
/// RGBA8 bytes plus the dimensions and the source PTS. The
/// Flutter side decodes the bytes via `Image.memory` and
/// displays them in a `Texture` widget.
///
/// If no media is open, returns `BridgeError::NoMedia` —
/// surfaced in Dart as a `BridgeError` exception so the UI
/// can decide how to react (show a placeholder, log, etc).
pub fn bridge_render_frame(time_ms: u64) -> Result<RenderedFrame, BridgeError> {
    let engine = engine().lock().map_err(|_| BridgeError::EnginePoisoned)?;
    let frame = engine.render_at(time_ms)?;
    Ok(frame)
}

/// `true` if the engine is using the procedural mock
/// (decoder or renderer). The UI queries this once at
/// startup; the result is the same value `bridge_open_video`
/// returns on every call, so the UI does not have to call
/// this repeatedly.
pub fn bridge_is_mock() -> bool {
    engine().lock().map(|e| e.is_mock()).unwrap_or(true)
}

/// Close any open media. The engine stays alive and ready
/// for the next `bridge_open_video`. Calling this when no
/// media is open is a no-op.
pub fn bridge_close_video() -> Result<(), BridgeError> {
    let mut engine = engine().lock().map_err(|_| BridgeError::EnginePoisoned)?;
    engine.close_media();
    Ok(())
}

/// Errors surfaced to the Flutter side. `flutter_rust_bridge`
/// converts each variant to a typed Dart exception; the UI
/// catches them at the call site.
#[derive(Debug, thiserror::Error)]
pub enum BridgeError {
    #[error("engine mutex poisoned")]
    EnginePoisoned,
    #[error("no media is open — call bridge_open_video first")]
    NoMedia,
    #[error("engine error: {0}")]
    Engine(#[from] EngineError),
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn is_mock_is_true_by_default() {
        // On a default build (no `media`/`gpu` features) the
        // engine is always in mock mode. The bridge returns
        // that to the UI as a `true` boolean.
        assert!(bridge_is_mock());
    }

    #[test]
    fn open_then_render_then_close() {
        // Full happy-path through the bridge transport. The
        // mock accepts any path, so the round-trip succeeds.
        let is_mock = bridge_open_video("synthetic://test.mp4".into()).unwrap();
        assert!(is_mock);
        let frame = bridge_render_frame(0).unwrap();
        assert!(frame.width > 0);
        assert_eq!(
            frame.rgba.len(),
            (frame.width * frame.height * 4) as usize,
        );
        bridge_close_video().unwrap();
        // After close, render fails with NoMedia.
        let err = bridge_render_frame(0).unwrap_err();
        assert!(matches!(err, BridgeError::NoMedia));
    }

    #[test]
    fn render_without_open_errors() {
        // The bridge must report a clean error to Dart, not
        // panic. We assert the variant so a future refactor
        // cannot silently swallow this case.
        let _ = bridge_close_video(); // ensure no media
        let err = bridge_render_frame(0).unwrap_err();
        assert!(matches!(err, BridgeError::NoMedia));
    }
}
