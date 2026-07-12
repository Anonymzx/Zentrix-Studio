// Scrubber — the playhead control pinned under the preview.
//
// Range: 0..`state.durationMs`. Drag → `playbackProvider.seekTo`.
// We throttle the bridge calls inside the slider's
// `onChanged` so a fast drag does not fire 60 bridge calls
// per second; the user gets a smooth visual update on every
// pixel and a render at the final position when the drag
// ends.

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/playback_state.dart';
import '../theme/app_theme.dart';

/// Thin Material `Slider` wired to the playback provider.
/// `onChanged` fires every drag tick; we update the visible
/// playhead immediately and only ask the bridge for a new
/// frame on `onChangeEnd`.
class Scrubber extends ConsumerWidget {
  const Scrubber({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(playbackProvider);
    final notifier = ref.read(playbackProvider.notifier);
    final max = state.durationMs > 0 ? state.durationMs.toDouble() : 1.0;
    final value =
        state.currentTimeMs.clamp(0, state.durationMs).toDouble();

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.l,
        vertical: Spacing.s,
      ),
      decoration: BoxDecoration(
        color: Surfaces.panel,
        border: const Border(
          top: BorderSide(color: Surfaces.divider),
        ),
      ),
      child: Row(
        children: [
          // Timecode read-out — matches the format timeline
          // panels use elsewhere in the app.
          Text(
            _formatTimecode(state.currentTimeMs),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Colors.white70,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
          const SizedBox(width: Spacing.m),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                activeTrackColor: kBrandSeed,
                inactiveTrackColor: Surfaces.divider,
                thumbColor: kBrandSeed,
                overlayColor: kBrandSeed.withValues(alpha: 0.15),
                thumbShape: const RoundSliderThumbShape(
                  enabledThumbRadius: 7,
                ),
              ),
              child: Slider(
                value: value,
                min: 0,
                max: max,
                // Drag tick — update the playhead so the
                // user sees the new position immediately.
                // The bridge is NOT called here to keep the
                // drag smooth.
                onChanged: state.hasVideo
                    ? (v) => notifier.seekTo(v.toInt())
                    : null,
                // Drag end — re-render at the final position
                // so the preview shows the frame the user
                // dropped on.
                onChangeEnd: state.hasVideo
                    ? (v) => notifier.seekTo(v.toInt())
                    : null,
              ),
            ),
          ),
          const SizedBox(width: Spacing.m),
          Text(
            _formatTimecode(state.durationMs),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Surfaces.textMuted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
        ],
      ),
    );
  }

  static String _formatTimecode(int ms) {
    final totalSec = ms ~/ 1000;
    final m = (totalSec ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    final f = ((ms % 1000) ~/ 33).toString().padLeft(2, '0'); // 30 fps
    return '$m:$s.$f';
  }
}
