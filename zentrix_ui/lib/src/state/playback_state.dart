// Playback state — the bridge-backed counterpart to
// `editor_state.dart`.
//
// `editor_state.dart` owns *UI* selections (tool, library tab,
// theme). This file owns *playback* state — the playhead, the
// open-media path, the mock badge — and talks to the Rust
// engine through `bridge.dart`.
//
// Kept as a separate provider on purpose: the timeline scrubber
// and the preview surface both want to read & write
// `currentTimeMs` at 30 Hz, and the app-bar transport also
// wants to read `isPlaying`. Splitting playback from
// `editor_state` lets each provider rebuild only the widgets
// that depend on it.

import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bridge/bridge.dart';

/// Default duration (in ms) when no media is open and the
/// scrubber has nothing to size against. 10 s matches the
/// Phase-3 mock so the user can drag the playhead through a
/// reasonable range before opening a real file.
const int kDefaultScrubberDurationMs = 10000;

/// One frame returned by the bridge. Mirrors the Rust
/// `RenderedFrame` (width, height, pts_ms, rgba) one-for-one
/// so the UI doesn't need to translate.
@immutable
class RenderedFrame {
  const RenderedFrame({
    required this.width,
    required this.height,
    required this.ptsMs,
    required this.rgba,
  });

  final int width;
  final int height;
  final int ptsMs;
  final Uint8List rgba;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RenderedFrame &&
          other.width == width &&
          other.height == height &&
          other.ptsMs == ptsMs &&
          other.rgba.length == rgba.length;

  @override
  int get hashCode => Object.hash(width, height, ptsMs, rgba.length);
}

/// Immutable snapshot of playback state.
@immutable
class PlaybackState {
  const PlaybackState({
    this.currentTimeMs = 0,
    this.durationMs = kDefaultScrubberDurationMs,
    this.isPlaying = false,
    this.hasVideo = false,
    this.isMock = true,
    this.currentPath,
    this.lastFrame,
  });

  final int currentTimeMs;
  final int durationMs;
  final bool isPlaying;
  final bool hasVideo;
  final bool isMock;
  final String? currentPath;
  final RenderedFrame? lastFrame;

  PlaybackState copyWith({
    int? currentTimeMs,
    int? durationMs,
    bool? isPlaying,
    bool? hasVideo,
    bool? isMock,
    String? currentPath,
    bool clearPath = false,
    RenderedFrame? lastFrame,
    bool clearFrame = false,
  }) {
    return PlaybackState(
      currentTimeMs: currentTimeMs ?? this.currentTimeMs,
      durationMs: durationMs ?? this.durationMs,
      isPlaying: isPlaying ?? this.isPlaying,
      hasVideo: hasVideo ?? this.hasVideo,
      isMock: isMock ?? this.isMock,
      currentPath: clearPath ? null : (currentPath ?? this.currentPath),
      lastFrame: clearFrame ? null : (lastFrame ?? this.lastFrame),
    );
  }
}

/// The Riverpod notifier. All mutations go through one of the
/// intent methods below; the rest of the app reads `state` or
/// `ref.watch(playbackProvider)`.
class PlaybackNotifier extends Notifier<PlaybackState> {
  @override
  PlaybackState build() {
    // The mock flag is decided once at startup so the UI can
    // show a "MOCK" badge without re-querying per frame.
    final isMock = rustLib.bridgeIsMock();
    return PlaybackState(isMock: isMock);
  }

  // ---- Transport --------------------------------------------------------

  /// Open a media file. Sets `hasVideo` and `currentPath`,
  /// and asks the bridge for the initial frame at time 0.
  Future<void> openVideo(String path) async {
    try {
      final isMock = await rustLib.bridgeOpenVideo(path: path);
      state = state.copyWith(
        hasVideo: true,
        isMock: isMock,
        currentPath: path,
        currentTimeMs: 0,
        isPlaying: false,
      );
      await renderAt(0);
    } catch (e) {
      // The bridge surfaces the error as a Dart exception.
      // We log it and leave `hasVideo` false so the UI keeps
      // the placeholder. A real error toast is Phase 4 work.
      debugPrint('PlaybackNotifier.openVideo failed: $e');
    }
  }

  /// Close the current media. Resets to the placeholder
  /// canvas. Safe to call when no media is open.
  Future<void> closeVideo() async {
    try {
      await rustLib.bridgeCloseVideo();
    } catch (_) {
      // Best-effort: the placeholder canvas is fine even if
      // the bridge call failed.
    }
    state = state.copyWith(
      hasVideo: false,
      isPlaying: false,
      currentTimeMs: 0,
      clearPath: true,
      clearFrame: true,
    );
  }

  /// Seek the playhead. Triggers a render at the new
  /// position. Throttled upstream by the scrubber's drag
  /// handler so the bridge is not called per pixel.
  Future<void> seekTo(int ms) async {
    final clamped = ms.clamp(0, state.durationMs).toInt();
    state = state.copyWith(currentTimeMs: clamped);
    if (state.hasVideo) {
      await renderAt(clamped);
    }
  }

  /// Toggle play/pause. Phase 3 leaves actual playback timing
  /// to the user — pressing play just flips the flag and
  /// re-renders at the current position. The real vsync loop
  /// is Phase 4.
  void togglePlay() {
    state = state.copyWith(isPlaying: !state.isPlaying);
  }

  // ---- Frame fetch ------------------------------------------------------

  /// Pull a frame from the bridge at `timeMs` and stash it
  /// in state. The preview surface rebuilds from
  /// `state.lastFrame` via `Image.memory`.
  Future<void> renderAt(int timeMs) async {
    if (!state.hasVideo) return;
    try {
      final f = await rustLib.bridgeRenderFrame(timeMs: timeMs);
      state = state.copyWith(
        currentTimeMs: timeMs,
        lastFrame: RenderedFrame(
          width: f.width,
          height: f.height,
          ptsMs: f.ptsMs,
          rgba: f.rgba,
        ),
      );
    } catch (e) {
      debugPrint('PlaybackNotifier.renderAt failed: $e');
    }
  }
}

final playbackProvider =
    NotifierProvider<PlaybackNotifier, PlaybackState>(
  PlaybackNotifier.new,
);
