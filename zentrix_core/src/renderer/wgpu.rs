//! wgpu-based GPU renderer.
//!
//! Compiled only when the `gpu` feature is enabled. Phase-3 stub
//! that documents the real implementation: a `wgpu::Device` +
//! `wgpu::Queue`, a fullscreen-quad pipeline driven by
//! `shaders/fullscreen.wgsl`, and a `wgpu::Texture` upload per
//! decoded frame.
//!
//! The wgpu 22.x API is async, so the constructor is async and
//! callers `await` it. The render call itself is sync — once the
//! device and queue exist, frame submission is fire-and-forget.
//!
//! Per the master-prompt hard rule (Windows host, Linux/Android
//! targets), we do **not** attempt to initialise wgpu on the
//! Windows build. The `Renderer` dispatcher falls back to the
//! mock so the bridge stays functional.

use super::{RenderedFrame, Renderer, RendererError, VideoFrame};

/// Stub type used when the `gpu` feature is off. Lets the
/// `Renderer` enum keep a single shape across feature
/// configurations so the bridge codegen stays simple. The
/// real `WgpuRenderer` (with `wgpu::Device` and queue) is
/// behind the `gpu` feature flag and returns
/// `RendererError::Unimplemented` in Phase 3.
#[derive(Debug, Default, Clone)]
pub struct WgpuRenderer;

impl WgpuRenderer {
    pub async fn new() -> Result<Self, RendererError> {
        // TODO: Fix on Linux target — wire
        //   wgpu::Instance::new(wgpu::InstanceDescriptor {
        //     backends: wgpu::Backends::VULKAN, ... })
        //   then request_adapter + request_device. Vulkan
        //   only so we don't pick a Windows-only backend on
        //   the build host.
        Err(RendererError::Unimplemented)
    }
}

impl Renderer for WgpuRenderer {
    fn render(&self, _frame: &VideoFrame) -> Result<RenderedFrame, RendererError> {
        Err(RendererError::Unimplemented)
    }
    fn is_mock(&self) -> bool { false }
}
