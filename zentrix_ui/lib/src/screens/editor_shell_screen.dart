// Main editor screen — the "shell" composed of:
//   - top app bar
//   - left library panel (icon rail + tab content)
//   - centre preview canvas
//   - bottom timeline panel
//
// Layout adapts via `LayoutBuilder`:
//   - Wide (>= 900 px): three-column shell. Library | Preview | (no
//     third column in Phase 2; reserved for properties panel in
//     Phase 3). Timeline spans the full bottom.
//   - Medium (>= 600 px): library panel collapses to icon-rail
//     width. Preview + timeline take the rest.
//   - Narrow (< 600 px): library panel becomes a hidden drawer
//     driven by a hamburger in the app bar. Preview + timeline
//     take the rest. (The hamburger is appended to the app bar
//     only when this screen is mounted — see `EditorAppBar`.)

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../widgets/editor_app_bar.dart';
import '../widgets/library_panel.dart';
import '../widgets/preview_canvas.dart';
import '../widgets/scrubber.dart';
import '../widgets/timeline_panel.dart';

/// Breakpoint below which the library collapses to a drawer.
const double _kDrawerBreakpoint = 600;

/// Breakpoint above which the library shows its full content column.
const double _kExpandedLibraryBreakpoint = 900;

class EditorShellScreen extends ConsumerStatefulWidget {
  const EditorShellScreen({super.key});

  @override
  ConsumerState<EditorShellScreen> createState() => _EditorShellScreenState();
}

class _EditorShellScreenState extends ConsumerState<EditorShellScreen> {
  /// Controls the hidden-drawer state for narrow screens.
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isDrawer = width < _kDrawerBreakpoint;
        final isExpandedLibrary = width >= _kExpandedLibraryBreakpoint;

        final body = Column(
          children: [
            Expanded(
              child: Row(
                children: [
                  if (!isDrawer) ...[
                    SizedBox(
                      // On medium widths the library is just the
                      // icon rail; on wide widths it shows the full
                      // tab content next to the rail.
                      width: isExpandedLibrary
                          ? kLibraryPanelWidth
                          : kLibraryPanelCollapsedWidth,
                      child: const LibraryPanel(),
                    ),
                    Container(width: 1, color: Theme.of(context).dividerColor),
                  ],
                  const Expanded(child: PreviewCanvas()),
                ],
              ),
            ),
            Container(height: 1, color: Theme.of(context).dividerColor),
            const Scrubber(),
            Container(height: 1, color: Theme.of(context).dividerColor),
            const TimelinePanel(),
          ],
        );

        if (!isDrawer) {
          return Scaffold(
            appBar: const EditorAppBar(),
            body: body,
          );
        }

        // Narrow-screen fallback: the library becomes a drawer.
        return Scaffold(
          key: _scaffoldKey,
          appBar: EditorAppBar(
            // Phase 2: the drawer is opened via the leading slot of
            // the app bar when on a narrow screen. We use a
            // builder-less hamburger because the EditorAppBar is a
            // self-contained widget.
            leading: IconButton(
              icon: const Icon(Icons.menu),
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            ),
          ),
          drawer: const SizedBox(
            width: kLibraryPanelWidth,
            child: LibraryPanel(),
          ),
          body: body,
        );
      },
    );
  }
}
