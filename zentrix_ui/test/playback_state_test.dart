// Unit tests for the playback state notifier.
//
// These tests exercise the state-machine surface of
// `PlaybackNotifier` without touching the bridge. The bridge
// is stubbed via the hand-rolled `bridge.dart` which returns
// deterministic mock values; we wrap the notifier in a
// `ProviderContainer` so each test gets a fresh state.

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zentrix_ui/src/state/playback_state.dart';

ProviderContainer _container() => ProviderContainer();

void main() {
  group('PlaybackState defaults', () {
    test('mock flag is read from the bridge at startup', () {
      final c = _container();
      addTearDown(c.dispose);
      final state = c.read(playbackProvider);
      // The hand-rolled stub returns `true` for `bridgeIsMock`
      // when the native library is not on disk.
      expect(state.isMock, isTrue);
      expect(state.hasVideo, isFalse);
      expect(state.isPlaying, isFalse);
      expect(state.currentTimeMs, 0);
      expect(state.lastFrame, isNull);
    });
  });

  group('PlaybackNotifier.togglePlay', () {
    test('flips isPlaying back and forth', () {
      final c = _container();
      addTearDown(c.dispose);
      final n = c.read(playbackProvider.notifier);
      expect(c.read(playbackProvider).isPlaying, isFalse);
      n.togglePlay();
      expect(c.read(playbackProvider).isPlaying, isTrue);
      n.togglePlay();
      expect(c.read(playbackProvider).isPlaying, isFalse);
    });
  });

  group('PlaybackNotifier.closeVideo', () {
    test('resets hasVideo and clears path', () async {
      final c = _container();
      addTearDown(c.dispose);
      // Manually mark hasVideo=true so we can verify close
      // clears it; we do this via the notifier's mutable
      // state rather than openVideo so the test stays
      // synchronous and does not depend on the bridge
      // returning in a specific order.
      c.read(playbackProvider.notifier).state =
          c.read(playbackProvider).copyWith(
                hasVideo: true,
                currentPath: 'synthetic://x.mp4',
              );
      expect(c.read(playbackProvider).hasVideo, isTrue);
      await c.read(playbackProvider.notifier).closeVideo();
      final s = c.read(playbackProvider);
      expect(s.hasVideo, isFalse);
      expect(s.currentPath, isNull);
      expect(s.currentTimeMs, 0);
    });
  });

  group('RenderedFrame', () {
    test('equality ignores buffer contents but checks length', () {
      final a = RenderedFrame(
        width: 100, height: 50, ptsMs: 0,
        rgba: Uint8List.fromList(List.generate(100 * 50 * 4, (i) => i % 256)),
      );
      final b = RenderedFrame(
        width: 100, height: 50, ptsMs: 0,
        rgba: Uint8List.fromList(List.generate(100 * 50 * 4, (i) => 0)),
      );
      // Different bytes, same dimensions + length → equal
      // (the playback view treats the bytes as opaque and
      // re-decodes on length change only).
      expect(a, equals(b));
      final c2 = RenderedFrame(
        width: 100, height: 50, ptsMs: 0,
        rgba: Uint8List.fromList(List.generate(100 * 50 * 4 - 1, (i) => 0)),
      );
      expect(a, isNot(equals(c2)));
    });
  });
}
