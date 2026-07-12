// Left-side panel of the editor shell.
//
// Hosts a vertical strip of icons that switch the inner tab content
// (Media / Audio / Text / Effects / Transitions). On narrow screens
// the panel collapses into a hidden drawer that the user can open
// with a hamburger button in the app bar (Phase 2 ships only the
// width-collapse; the drawer scaffold is a Phase 3 add-on).
//
// The visible tab is driven by `editorProvider.activeTab` so the
// panel rebuilds when the user switches tabs elsewhere.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/editor_state.dart';
import '../theme/app_theme.dart';

/// Width of the panel when fully expanded on desktop.
const double kLibraryPanelWidth = 280;

/// Width of the panel when collapsed to icon-rail mode.
const double kLibraryPanelCollapsedWidth = 64;

/// The default placeholder count for a "library" tab list. Phase 3+
/// will replace these with real media / asset entries.
const int _kPlaceholderCount = 8;

class LibraryPanel extends ConsumerWidget {
  const LibraryPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editor = ref.watch(editorProvider);
    final notifier = ref.read(editorProvider.notifier);

    return Container(
      color: Surfaces.panel,
      child: Row(
        children: [
          // Vertical icon rail — always visible, drives the tab
          // selection on the right.
          _IconRail(
            active: editor.activeTab,
            onSelected: notifier.selectTab,
          ),
          Container(width: 1, color: Surfaces.divider),
          // Tab content. Width is determined by the parent; on
          // narrow screens the parent gives us zero width and we
          // show nothing.
          Expanded(child: _TabContent(tab: editor.activeTab)),
        ],
      ),
    );
  }
}

/// Vertical icon rail on the left edge of the library panel.
class _IconRail extends StatelessWidget {
  const _IconRail({required this.active, required this.onSelected});

  final LibraryTab active;
  final ValueChanged<LibraryTab> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: kLibraryPanelCollapsedWidth,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: Spacing.s),
        children: [
          for (final tab in LibraryTab.values)
            _IconRailButton(
              tab: tab,
              active: tab == active,
              onTap: () => onSelected(tab),
            ),
        ],
      ),
    );
  }
}

class _IconRailButton extends StatelessWidget {
  const _IconRailButton({
    required this.tab,
    required this.active,
    required this.onTap,
  });

  final LibraryTab tab;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tab.label,
      // Tooltips on vertical rails feel weird on the right; pin
      // them to the right edge.
      preferBelow: false,
      verticalOffset: 0,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.s,
          vertical: Spacing.xxs,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(Radii.m),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: Spacing.m),
              decoration: BoxDecoration(
                color: active
                    ? kBrandSeed.withValues(alpha: 0.18)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(Radii.m),
                border: Border(
                  left: BorderSide(
                    color: active ? kBrandSeed : Colors.transparent,
                    width: 2,
                  ),
                ),
              ),
              child: Icon(
                tab.icon,
                size: 20,
                color: active ? Colors.white : Surfaces.textMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The body of the active tab. Just a placeholder list — the real
/// data sources land in Phase 3+ (file picker, effect registry, etc.).
class _TabContent extends StatelessWidget {
  const _TabContent({required this.tab});

  final LibraryTab tab;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(Spacing.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tab.label,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: Spacing.xs),
          Text(
            'Drag assets here, or use the import button.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: Spacing.l),
          Expanded(
            child: ListView.separated(
              itemCount: _kPlaceholderCount,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: Spacing.s),
              itemBuilder: (context, index) => _PlaceholderAsset(
                label: '${tab.label} item ${index + 1}',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A grey rectangle that stands in for a media thumbnail / audio
/// waveform / text preset. Keeping it visually consistent across
/// tabs means the empty state reads as a feature, not as broken UI.
class _PlaceholderAsset extends StatelessWidget {
  const _PlaceholderAsset({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Spacing.m),
      decoration: BoxDecoration(
        color: Surfaces.track,
        borderRadius: BorderRadius.circular(Radii.m),
        border: Border.all(color: Surfaces.divider),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Surfaces.editorBackground,
              borderRadius: BorderRadius.circular(Radii.s),
            ),
            child: const Icon(
              Icons.image_outlined,
              color: Surfaces.textMuted,
              size: 18,
            ),
          ),
          const SizedBox(width: Spacing.m),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
