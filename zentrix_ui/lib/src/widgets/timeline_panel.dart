// Bottom panel: the timeline.
//
// Phase 2 ships the visual structure: a fixed-height panel with
// a time ruler across the top and a stack of empty track lanes
// underneath. The playhead is a static vertical line for now;
// dragging and clip placement land in Phase 3.
//
// Width is whatever the parent gives us; the timeline scrolls
// horizontally on overflow.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/editor_state.dart';
import '../theme/app_theme.dart';

/// Default height of the timeline panel.
const double kTimelineHeight = 220;

/// Number of placeholder tracks shown by default.
const int _kPlaceholderTrackCount = 3;

/// Number of ticks drawn on the ruler.
const int _kRulerTickCount = 24;

class TimelinePanel extends ConsumerWidget {
  const TimelinePanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPlaying = ref.watch(
      editorProvider.select((s) => s.isPlaying),
    );

    return Container(
      height: kTimelineHeight,
      color: Surfaces.editorBackground,
      child: Column(
        children: [
          // Toolbar row above the ruler. Carries zoom controls
          // (no-op in Phase 2) and a play-time counter.
          _TimelineToolbar(isPlaying: isPlaying),
          Container(height: 1, color: Surfaces.divider),
          // Main timeline area: ruler on top, tracks below.
          Expanded(
            child: Row(
              children: [
                const _TrackHeaderRail(),
                Container(width: 1, color: Surfaces.divider),
                Expanded(
                  child: Stack(
                    children: [
                      // Tracks and ruler scroll together.
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SizedBox(
                          width: _kRulerTickCount * 60.0,
                          child: Column(
                            children: [
                              const _TimeRuler(),
                              for (var i = 0;
                                  i < _kPlaceholderTrackCount;
                                  i++)
                                _TrackLane(index: i),
                            ],
                          ),
                        ),
                      ),
                      // Static playhead. Phase 3 makes it drag.
                      const Positioned(
                        top: 0,
                        bottom: 0,
                        left: 200,
                        child: _Playhead(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Top toolbar of the timeline. Carries zoom controls and the
/// playhead time display. Phase 2 keeps the actions as no-ops.
class _TimelineToolbar extends StatelessWidget {
  const _TimelineToolbar({required this.isPlaying});

  final bool isPlaying;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.l),
        child: Row(
          children: [
            const Icon(Icons.av_timer, size: 16, color: Surfaces.textMuted),
            const SizedBox(width: Spacing.s),
            Text(
              '00:00:00:00',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                  ),
            ),
            const Spacer(),
            IconButton(
              icon: const Icon(Icons.zoom_out, size: 18),
              color: Surfaces.textMuted,
              onPressed: () {},
              tooltip: 'Zoom out',
            ),
            IconButton(
              icon: const Icon(Icons.zoom_in, size: 18),
              color: Surfaces.textMuted,
              onPressed: () {},
              tooltip: 'Zoom in',
            ),
            const SizedBox(width: Spacing.s),
            // Transport indicator — small dot that lights up when
            // playing. Cheap and unobtrusive feedback that the
            // play/pause button in the app bar is actually doing
            // something.
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: isPlaying ? Colors.greenAccent : Surfaces.textMuted,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The fixed-width strip on the left of the timeline that holds
/// per-track headers. Empty in Phase 2 — Phase 3 will put mute/
/// solo/lock buttons in here.
class _TrackHeaderRail extends StatelessWidget {
  const _TrackHeaderRail();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 80,
      child: Column(
        children: [
          // Empty space to align with the ruler above.
          SizedBox(
            height: 28,
            child: Container(
              color: Surfaces.panel,
              alignment: Alignment.center,
              child: Text(
                'Tracks',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          ),
          Container(height: 1, color: Surfaces.divider),
          for (var i = 0; i < _kPlaceholderTrackCount; i++)
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Surfaces.panel,
                  border: Border(
                    bottom: BorderSide(
                      color: Surfaces.divider,
                      width: i == _kPlaceholderTrackCount - 1 ? 0 : 0.5,
                    ),
                  ),
                ),
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: Spacing.s),
                child: Text(
                  'Track ${i + 1}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Time ruler with evenly-spaced tick marks. We don't draw second
/// labels yet — Phase 3 will scale the labels to the current zoom
/// level.
class _TimeRuler extends StatelessWidget {
  const _TimeRuler();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      color: Surfaces.panel,
      child: Row(
        children: [
          for (var i = 0; i < _kRulerTickCount; i++)
            SizedBox(
              width: 60,
              child: CustomPaint(
                painter: _RulerTickPainter(isMajor: i % 4 == 0),
              ),
            ),
        ],
      ),
    );
  }
}

class _RulerTickPainter extends CustomPainter {
  _RulerTickPainter({required this.isMajor});

  final bool isMajor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = isMajor ? Colors.white38 : Colors.white24
      ..strokeWidth = 1;
    final h = isMajor ? size.height * 0.55 : size.height * 0.3;
    canvas.drawLine(
      Offset(0, size.height),
      Offset(0, size.height - h),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _RulerTickPainter oldDelegate) =>
      oldDelegate.isMajor != isMajor;
}

/// A single empty track lane. Renders as a darker rectangle with a
/// subtle inner border so the empty state still reads as "a track
/// is here", not "the app is broken".
class _TrackLane extends StatelessWidget {
  const _TrackLane({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(
          horizontal: Spacing.xs,
          vertical: 2,
        ),
        decoration: BoxDecoration(
          color: Surfaces.track,
          borderRadius: BorderRadius.circular(Radii.s),
          border: Border.all(color: Surfaces.divider),
        ),
        child: index == 0
            ? Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 120,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  height: 24,
                  decoration: BoxDecoration(
                    color: kBrandSeed.withValues(alpha: 0.25),
                    border: Border.all(
                      color: kBrandSeed.withValues(alpha: 0.5),
                    ),
                    borderRadius: BorderRadius.circular(Radii.s),
                  ),
                ),
              )
            : const SizedBox.shrink(),
      ),
    );
  }
}

/// The playhead: a vertical line with a draggable-looking handle on
/// top. Static in Phase 2; Phase 3 wires up the drag.
class _Playhead extends StatelessWidget {
  const _Playhead();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        width: 12,
        child: Column(
          children: [
            // Handle (a small triangle / pentagon).
            Container(
              width: 12,
              height: 12,
              decoration: const BoxDecoration(
                color: Colors.redAccent,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(2),
                  bottomRight: Radius.circular(2),
                ),
              ),
            ),
            Expanded(
              child: Container(
                width: 1.5,
                color: Colors.redAccent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
