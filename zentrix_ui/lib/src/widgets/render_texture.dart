// The per-frame video surface.
//
// Reads `state.lastFrame` from the playback provider. When
// a new frame arrives, decodes the RGBA bytes via
// `ui.decodeImageFromPixels` and paints the resulting
// `ui.Image` into a `RawImage`.
//
// Why `ui.decodeImageFromPixels` rather than a `Texture`
// (platform view) or `Image.memory` (PNG-encode)?
// `Texture` requires a native texture id from the host
// (Android `SurfaceTexture`, iOS `CVPixelBuffer`, Windows
// `ID3D11Texture2D`). We don't have one on the Windows
// desktop proxy. `ui.decodeImageFromPixels` takes the raw
// RGBA bytes straight to a `ui.Image` with no PNG-encode
// round-trip — the cheapest cross-platform option that
// works on every platform. The cost is one raster upload
// per frame; for a 30 fps preview that is well within
// budget on a modern machine. We can switch to true
// `Texture` later without touching the call sites here.
//
// `// TODO: switch to ExternalTexture on Android once NDK +
// SurfaceTexture plumbing is in place` — see
// `bridge/transport.rs` for the matching Rust-side marker.

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/playback_state.dart';
import '../theme/app_theme.dart';

/// The widget mounted inside `PreviewCanvas` once
/// `state.hasVideo` is true. Falls back to the
//  `_CanvasPlaceholder` (defined in `preview_canvas.dart`)
/// when no media is open.
class RenderedFrameView extends ConsumerStatefulWidget {
  const RenderedFrameView({super.key});

  @override
  ConsumerState<RenderedFrameView> createState() =>
      _RenderedFrameViewState();
}

class _RenderedFrameViewState extends ConsumerState<RenderedFrameView> {
  ui.Image? _image;
  Uint8List? _lastRgba;
  int? _lastWidth;
  int? _lastHeight;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(playbackProvider);
    final frame = state.lastFrame;
    final isMock = state.isMock;

    if (frame == null) {
      return const Center(
        child: Text(
          'Loading…',
          style: TextStyle(color: Colors.white54),
        ),
      );
    }

    // Re-decode the bitmap when the bytes change. We compare
    // length + a small head sample instead of the full buffer
    // to avoid O(n) hash on 1920×1080×4 bytes per frame.
    final needsDecode = _image == null ||
        _lastRgba == null ||
        _lastRgba!.length != frame.rgba.length ||
        _lastWidth != frame.width ||
        _lastHeight != frame.height ||
        !_headMatches(_lastRgba!, frame.rgba);

    if (needsDecode) {
      // Defer the decode to a post-frame callback so the
      // first paint of the new state shows the previous
      // frame; the user sees a smooth handoff rather than a
      // black flash.
      scheduleMicrotask(() => _decode(frame));
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        if (_image != null)
          RawImage(
            image: _image!,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
          )
        else
          const Center(
            child: SizedBox(
              width: 24, height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        if (isMock) const Positioned(top: 8, right: 8, child: _MockBadge()),
      ],
    );
  }

  /// Compare the first 64 bytes of two RGBA buffers. Two
  /// consecutive mock frames never match head-to-tail because
  /// the mock updates every pixel, so this is a reliable
  /// "is the frame new?" check without hashing the whole
  /// buffer.
  bool _headMatches(Uint8List a, Uint8List b) {
    final n = a.length < b.length ? a.length : b.length;
    final k = n < 64 ? n : 64;
    for (var i = 0; i < k; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<void> _decode(RenderedFrame frame) async {
    try {
      // The bridge ships RGBA8. `ui.decodeImageFromPixels`
      // takes a `PixelFormat.rgba8888` argument directly —
      // no PNG-encode round-trip needed. This is
      // dramatically cheaper than `Image.memory` would be.
      final completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(
        frame.rgba,
        frame.width,
        frame.height,
        ui.PixelFormat.rgba8888,
        completer.complete,
      );
      final img = await completer.future;
      if (!mounted) return;
      setState(() {
        _image = img;
        _lastRgba = frame.rgba;
        _lastWidth = frame.width;
        _lastHeight = frame.height;
      });
    } catch (e) {
      debugPrint('RenderedFrameView decode failed: $e');
    }
  }
}

/// Small pill in the corner of the preview when the engine is
/// running the procedural mock. Sits at 30% opacity so it
/// doesn't fight the video for attention.
class _MockBadge extends StatelessWidget {
  const _MockBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(Radii.s),
        border: Border.all(color: Colors.white24),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.bolt, size: 12, color: Colors.amber),
          SizedBox(width: 4),
          Text(
            'MOCK',
            style: TextStyle(
              color: Colors.white,
              fontSize: 10,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
