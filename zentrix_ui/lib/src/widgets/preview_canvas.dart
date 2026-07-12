// Centre panel: the preview canvas.
//
// 16:9 box that hosts either the live video surface
// (`RenderedFrameView` once a file is open) or the static
// placeholder with the bridge-sourced background colour. The
// "which one wins?" decision is driven by
// `playbackProvider.hasVideo`, so the swap is purely
// reactive — no imperative setState in this widget.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/canvas_color_provider.dart';
import '../state/playback_state.dart';
import '../theme/app_theme.dart';
import 'render_texture.dart';

/// The centre preview canvas. Always renders a 16:9 box, padded
/// inside whatever space the parent gives it.
class PreviewCanvas extends ConsumerStatefulWidget {
  const PreviewCanvas({super.key});

  @override
  ConsumerState<PreviewCanvas> createState() => _PreviewCanvasState();
}

class _PreviewCanvasState extends ConsumerState<PreviewCanvas> {
  @override
  void initState() {
    super.initState();
    // Kick off the canvas-colour bridge call on first mount. We
    // don't `await` because we want the layout to render with
    // the fallback colour immediately; the loaded state will
    // trigger a rebuild when the bridge responds.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(canvasColorProvider.notifier).fetchColor();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorState = ref.watch(canvasColorProvider);
    final playback = ref.watch(playbackProvider);
    final color = switch (colorState) {
      CanvasColorLoaded(:final color) => color,
      _ => CanvasColorNotifier.fallbackColor,
    };

    return Container(
      color: Surfaces.editorBackground,
      padding: const EdgeInsets.all(Spacing.l),
      child: Center(
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Container(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(Radii.m),
              border: Border.all(color: Surfaces.divider),
            ),
            // Phase 3: when a video is open the placeholder is
            // replaced by the live frame view. The fallback
            // container colour stays as a backdrop for the
            // millisecond between open and first frame.
            child: playback.hasVideo
                ? const ClipRRect(
                    borderRadius: BorderRadius.all(Radius.circular(Radii.m)),
                    child: RenderedFrameView(),
                  )
                : const _CanvasPlaceholder(),
          ),
        ),
      ),
    );
  }
}

/// Content painted inside the preview canvas while we wait for
/// a real video surface. Uses a subtle radial gradient to
/// suggest depth without competing with the (future) video
/// frame.
class _CanvasPlaceholder extends StatelessWidget {
  const _CanvasPlaceholder();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _CornerBracketsPainter(),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.movie_filter_outlined,
              size: 56,
              color: Colors.white24,
            ),
            const SizedBox(height: Spacing.m),
            Text(
              'Preview Area',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white54,
                    letterSpacing: 0.5,
                  ),
            ),
            const SizedBox(height: Spacing.xs),
            Text(
              '16:9 · 1920×1080',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// Paints the four corner brackets you see in a film viewfinder.
/// Cheap visual cue that this *is* a canvas, not a button.
class _CornerBracketsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white24
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    const bracket = 18.0;
    const inset = 14.0;
    final w = size.width, h = size.height;

    // Top-left
    canvas.drawLine(const Offset(inset, inset),
        const Offset(inset + bracket, inset), paint);
    canvas.drawLine(const Offset(inset, inset),
        const Offset(inset, inset + bracket), paint);
    // Top-right
    canvas.drawLine(Offset(w - inset, inset),
        Offset(w - inset - bracket, inset), paint);
    canvas.drawLine(Offset(w - inset, inset),
        Offset(w - inset, inset + bracket), paint);
    // Bottom-left
    canvas.drawLine(Offset(inset, h - inset),
        Offset(inset + bracket, h - inset), paint);
    canvas.drawLine(Offset(inset, h - inset),
        Offset(inset, h - inset - bracket), paint);
    // Bottom-right
    canvas.drawLine(Offset(w - inset, h - inset),
        Offset(w - inset - bracket, h - inset), paint);
    canvas.drawLine(Offset(w - inset, h - inset),
        Offset(w - inset, h - inset - bracket), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
