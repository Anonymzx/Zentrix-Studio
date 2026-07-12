# ADR-0001: Rust + wgpu for the core engine

- **Status:** Accepted (Phase 1)
- **Deciders:** Architecture team
- **Date:** 2026-07-11

## Context

The video editor must run on Android, Windows, and Linux with 60 fps
playback and 4K export. The available choices for the core engine
were roughly:

- C++ with a per-platform UI (high maintenance, no memory safety).
- Rust with `wgpu` (chosen).
- Kotlin Multiplatform with Android NDK (two codebases for the engine).

## Decision

We use **Rust** for the core engine and **wgpu** for GPU rendering.

## Consequences

- Memory safety without garbage collection — fits Android's low-RAM tier.
- One engine codebase, three platforms.
- Cross-compilation to `aarch64-linux-android`, `x86_64-pc-windows-msvc`,
  and `x86_64-unknown-linux-gnu` is well-supported.
- WGSL gives us a single shader language that compiles to SPIR-V, MSL,
  HLSL, and GLSL.

## Trade-offs

- WGSL is younger than GLSL/HLSL; some advanced effects may need
  fallback paths.
- The Rust learning curve is real; we mitigate with strong CI tests
  and ADRs like this one.
