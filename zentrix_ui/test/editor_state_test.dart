// Smoke tests for the Phase-2 editor state. We don't trigger any
// FFI calls here; these tests cover the notifier's pure state
// transitions, which is enough to catch a regression where the
// app bar / left panel / transport buttons get out of sync.

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zentrix_ui/src/state/editor_state.dart';

void main() {
  group('EditorNotifier', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
      addTearDown(container.dispose);
    });

    test('starts with sensible defaults', () {
      final s = container.read(editorProvider);
      expect(s.selectedTool, EditorTool.select);
      expect(s.activeTab, LibraryTab.media);
      expect(s.isPlaying, isFalse);
      expect(s.themeMode, ThemeMode.dark);
    });

    test('selectTool changes the tool, no-op when same', () {
      final n = container.read(editorProvider.notifier);
      n.selectTool(EditorTool.cut);
      expect(container.read(editorProvider).selectedTool, EditorTool.cut);
      n.selectTool(EditorTool.cut); // no-op
      expect(container.read(editorProvider).selectedTool, EditorTool.cut);
    });

    test('selectTab changes the active library tab', () {
      final n = container.read(editorProvider.notifier);
      n.selectTab(LibraryTab.effects);
      expect(container.read(editorProvider).activeTab, LibraryTab.effects);
    });

    test('togglePlay flips isPlaying and back', () {
      final n = container.read(editorProvider.notifier);
      expect(container.read(editorProvider).isPlaying, isFalse);
      n.togglePlay();
      expect(container.read(editorProvider).isPlaying, isTrue);
      n.togglePlay();
      expect(container.read(editorProvider).isPlaying, isFalse);
    });

    test('toggleTheme switches dark <-> light', () {
      final n = container.read(editorProvider.notifier);
      expect(container.read(editorProvider).themeMode, ThemeMode.dark);
      n.toggleTheme();
      expect(container.read(editorProvider).themeMode, ThemeMode.light);
      n.toggleTheme();
      expect(container.read(editorProvider).themeMode, ThemeMode.dark);
    });

    test('EditorState equality is value-based', () {
      const a = EditorState();
      const b = EditorState();
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });
  });
}
