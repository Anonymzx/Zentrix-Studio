//! Video playback and timeline logic.
//!
//! Owns the project model, the decoder, and the renderer. The
//! public surface is the [`Engine`] type in [`playback`]; the
//! data model lives in [`timeline`].

pub mod playback;
pub mod timeline;

pub use playback::{Engine, EngineError};
pub use timeline::{
    Clip, Project, ProjectSettings, Track, TrackError, TrackKind,
};
