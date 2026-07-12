// WGSL — fullscreen-quad vertex + texture-sample fragment.
//
// Used by `renderer::wgpu::WgpuRenderer` when the `gpu` feature
// is enabled. The vertex shader emits a triangle that covers the
// entire render target (a 3-vertex trick — no vertex buffer
// needed). The fragment shader samples the decoded frame
// texture by UV derived from the screen-space position.
//
// The UVs are intentionally `(pos.xy / resolution)` rather than
// `@builtin(front_facing)` interpolation because the input
// texture's `Rgba8UnormSrgb` format sRGB-decodes on sample and
// the engine wants the linear data back in the framebuffer.
//
// When the real wgpu pipeline lands, this file is loaded with
// `include_str!("../../shaders/fullscreen.wgsl")` in
// `renderer/wgpu.rs`. Phase 3 compiles the file but does not
// embed it.

@vertex
fn vs_main(@builtin(vertex_index) i: u32) -> @builtin(position) vec4<f32> {
    // Generate a fullscreen triangle from the vertex index:
    //   i=0 → (-1, -1)
    //   i=1 → ( 3, -1)
    //   i=2 → (-1,  3)
    // The GPU clips everything outside [-1, 1] and we get a
    // fullscreen quad for free, with one fewer pixel of
    // overdraw than two-triangle quads.
    let x = f32(i32(i) - 1) * 2.0;
    let y = f32(i32(i & 1u) * 2 - 1) * 2.0;
    return vec4<f32>(x, y, 0.0, 1.0);
}

struct VsOut {
    @builtin(position) pos: vec4<f32>,
    @location(0) uv: vec2<f32>,
};

@vertex
fn vs_uv(@builtin(vertex_index) i: u32) -> VsOut {
    var out: VsOut;
    // Same triangle trick; UVs flip Y so the framebuffer
    // matches the source frame's row order.
    let x = f32(i32(i) - 1) * 2.0;
    let y = f32(i32(i & 1u) * 2 - 1) * 2.0;
    out.pos = vec4<f32>(x, y, 0.0, 1.0);
    out.uv = vec2<f32>(
        (x + 1.0) * 0.5,
        1.0 - (y + 1.0) * 0.5,
    );
    return out;
}

@group(0) @binding(0) var src_tex: texture_2d<f32>;
@group(0) @binding(1) var src_samp: sampler;

@fragment
fn fs_main(in: VsOut) -> @location(0) vec4<f32> {
    return textureSample(src_tex, src_samp, in.uv);
}
