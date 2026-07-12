// Editor state — the single source of truth for UI selections and
// transport (play/pause). Owned by Riverpod; the rest of the app
// either reads it (for rendering) or mutates it (via the notifier's
// intent methods).
//
// The state model is intentionally tiny in Phase 2: just enough to
// drive the app bar, the left-panel tabs, and the transport buttons.
// Phase 3+ replaces this with the real `Project` model and the
// playhead / clip-selection state.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The tool the user has selected in the top app bar. Drives the
/// cursor behaviour on the timeline and the preview canvas.
enum EditorTool {
  select,
  cut,
  text;

  /// Short, human-readable label for tooltips / menus.
  String get label => switch (this) {
        EditorTool.select => 'Select',
        EditorTool.cut => 'Cut',
        EditorTool.text => 'Text',
      };
}

/// The tab currently visible in the left panel.
enum LibraryTab {
  media,
  audio,
  text,
  effects,
  transitions;

  String get label => switch (this) {
        LibraryTab.media => 'Media',
        LibraryTab.audio => 'Audio',
        LibraryTab.text => 'Text',
        LibraryTab.effects => 'Effects',
        LibraryTab.transitions => 'Transitions',
      };

  IconData get icon => switch (this) {
        LibraryTab.media => Icons.movie_outlined,
        LibraryTab.audio => Icons.audiotrack_outlined,
        LibraryTab.text => Icons.text_fields,
        LibraryTab.effects => Icons.auto_awesome_outlined,
        LibraryTab.transitions => Icons.swap_horiz,
      };
}

/// Immutable snapshot of the editor's UI state. Every field is
/// `final` so we get structural sharing for free (Riverpod compares
/// the previous and next state for rebuild skipping).
@immutable
class EditorState {
  const EditorState({
    this.selectedTool = EditorTool.select,
    this.activeTab = LibraryTab.media,
    this.isPlaying = false,
    this.themeMode = ThemeMode.dark,
  });

  final EditorTool selectedTool;
  final LibraryTab activeTab;
  final bool isPlaying;
  final ThemeMode themeMode;

  EditorState copyWith({
    EditorTool? selectedTool,
    LibraryTab? activeTab,
    bool? isPlaying,
    ThemeMode? themeMode,
  }) {
    return EditorState(
      selectedTool: selectedTool ?? this.selectedTool,
      activeTab: activeTab ?? this.activeTab,
      isPlaying: isPlaying ?? this.isPlaying,
      themeMode: themeMode ?? this.themeMode,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EditorState &&
          other.selectedTool == selectedTool &&
          other.activeTab == activeTab &&
          other.isPlaying == isPlaying &&
          other.themeMode == themeMode;

  @override
  int get hashCode =>
      Object.hash(selectedTool, activeTab, isPlaying, themeMode);
}

/// Riverpod notifier. Mutate via the intent methods, never by writing
/// to `state` from outside the notifier.
class EditorNotifier extends Notifier<EditorState> {
  @override
  EditorState build() => const EditorState();

  // ---- Tool / tab selection ---------------------------------------------
  void selectTool(EditorTool tool) {
    if (state.selectedTool == tool) return;
    state = state.copyWith(selectedTool: tool);
  }

  void selectTab(LibraryTab tab) {
    if (state.activeTab == tab) return;
    state = state.copyWith(activeTab: tab);
  }

  // ---- Transport --------------------------------------------------------
  void togglePlay() => state = state.copyWith(isPlaying: !state.isPlaying);
  void play() => state = state.copyWith(isPlaying: true);
  void pause() => state = state.copyWith(isPlaying: false);

  // ---- Theme ------------------------------------------------------------
  void setThemeMode(ThemeMode mode) {
    if (state.themeMode == mode) return;
    state = state.copyWith(themeMode: mode);
  }

  void toggleTheme() {
    state = state.copyWith(
      themeMode: state.themeMode == ThemeMode.dark
          ? ThemeMode.light
          : ThemeMode.dark,
    );
  }
}

final editorProvider =
    NotifierProvider<EditorNotifier, EditorState>(EditorNotifier.new);
