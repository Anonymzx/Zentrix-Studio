// Top app bar for the editor.
//
// Hosts: brand mark, project name (placeholder), undo/redo (no-op
// for now), tool selector (Select / Cut / Text), play/pause toggle,
// and the prominent "Export" action.
//
// Everything reads from the editor provider; the only local state
// is a temporary hover state for icon buttons (kept inside the
// buttons themselves).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/editor_state.dart';
import '../state/playback_state.dart';
import '../theme/app_theme.dart';

/// The compact, fixed-height bar that sits at the top of the editor.
class EditorAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const EditorAppBar({super.key, this.leading});

  /// Optional leading widget. Used on narrow screens where the
  /// library panel collapses into a drawer — the screen hands a
  /// hamburger `IconButton` in here.
  final Widget? leading;

  @override
  Size get preferredSize => const Size.fromHeight(52);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editor = ref.watch(editorProvider);
    final notifier = ref.read(editorProvider.notifier);
    // Phase 3: the play/pause button now drives the playback
    // provider, not the editor provider, so it can stop/start
    // the render loop on the Rust side. The icon is sourced
    // from `playbackProvider.isPlaying` for the same reason.
    final playback = ref.watch(playbackProvider);
    final playbackNotifier = ref.read(playbackProvider.notifier);

    return AppBar(
      leading: leading,
      titleSpacing: Spacing.l,
      title: Row(
        children: [
          // Brand mark — simple, clean, doesn't compete with the
          // working area for attention.
          const _BrandMark(),
          const SizedBox(width: Spacing.l),
          Container(
            width: 1,
            height: 24,
            color: Surfaces.divider,
          ),
          const SizedBox(width: Spacing.l),
          // Project name. Phase 2 ships a placeholder; Phase 3 wires
          // this to the open project.
          Text(
            'Untitled Project',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const Spacer(),
          // Undo / redo — wired to no-op callbacks in Phase 2.
          _IconAction(
            icon: Icons.undo,
            tooltip: 'Undo',
            onPressed: () {}, // TODO(phase-3): wire to history stack.
          ),
          const SizedBox(width: Spacing.xs),
          _IconAction(
            icon: Icons.redo,
            tooltip: 'Redo',
            onPressed: () {},
          ),
          const SizedBox(width: Spacing.l),
          // Tool selector — three buttons in a segmented look.
          _ToolSelector(
            selected: editor.selectedTool,
            onSelected: notifier.selectTool,
          ),
          const SizedBox(width: Spacing.l),
          // Transport — play / pause. Toggling drives the
          // playback notifier (and thus the bridge + timeline
          // widgets) reactively.
          _IconAction(
            icon: playback.isPlaying ? Icons.pause : Icons.play_arrow,
            tooltip: playback.isPlaying ? 'Pause' : 'Play',
            onPressed: playbackNotifier.togglePlay,
            highlight: true,
          ),
          const SizedBox(width: Spacing.l),
          // The "Export" CTA — the only filled button in the bar so
          // the user's eye lands on it when scanning the toolbar.
          FilledButton.icon(
            onPressed: () {}, // TODO(phase-4): wire to export flow.
            icon: const Icon(Icons.ios_share, size: 18),
            label: const Text('Export'),
          ),
        ],
      ),
    );
  }
}

/// Brand mark on the left of the app bar. Just text + a coloured
/// square — the logo lands in Phase 3.
class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: kBrandSeed,
            borderRadius: BorderRadius.circular(Radii.s),
          ),
        ),
        const SizedBox(width: Spacing.s),
        Text(
          'Zentrix',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(width: Spacing.xxs),
        Text(
          'Studio',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Surfaces.textMuted,
                fontWeight: FontWeight.w400,
              ),
        ),
      ],
    );
  }
}

/// Segmented selector for the three editor tools. Painted as a
/// single rounded container with three inside buttons so it reads
/// as one element rather than three.
class _ToolSelector extends StatelessWidget {
  const _ToolSelector({required this.selected, required this.onSelected});

  final EditorTool selected;
  final ValueChanged<EditorTool> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: Surfaces.panel,
        borderRadius: BorderRadius.circular(Radii.m),
        border: Border.all(color: Surfaces.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: EditorTool.values.map((tool) {
          final isActive = tool == selected;
          return _ToolButton(
            tool: tool,
            active: isActive,
            onTap: () => onSelected(tool),
          );
        }).toList(),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.tool,
    required this.active,
    required this.onTap,
  });

  final EditorTool tool;
  final bool active;
  final VoidCallback onTap;

  IconData get _icon => switch (tool) {
        EditorTool.select => Icons.touch_app_outlined,
        EditorTool.cut => Icons.content_cut,
        EditorTool.text => Icons.text_fields,
      };

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tool.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.s + 2),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(
            horizontal: Spacing.m,
            vertical: Spacing.s,
          ),
          decoration: BoxDecoration(
            color: active ? kBrandSeed : Colors.transparent,
            borderRadius: BorderRadius.circular(Radii.s + 2),
          ),
          child: Icon(
            _icon,
            size: 16,
            color: active ? Colors.white : Surfaces.textMuted,
          ),
        ),
      ),
    );
  }
}

/// Generic icon-only button used by undo / redo / play. The
/// `highlight` flag is for the play button, which gets a coloured
/// ring so the user notices it.
class _IconAction extends StatelessWidget {
  const _IconAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.highlight = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(Radii.s + 2),
          child: Container(
            padding: const EdgeInsets.all(Spacing.s),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Radii.s + 2),
              border: highlight
                  ? Border.all(color: kBrandSeed.withValues(alpha: 0.6))
                  : null,
            ),
            child: Icon(icon, size: 18, color: Colors.white),
          ),
        ),
      ),
    );
  }
}
