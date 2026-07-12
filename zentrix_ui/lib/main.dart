// Zentrix Studio — Flutter UI entry point.
//
// Phase 2 mounts the editor shell: the app bar, the library panel,
// the preview canvas, and the timeline are all wired into a single
// `EditorShellScreen`. The Phase-1 PoC screen is retained under a
// "/diagnostics" route so contributors can still verify the FFI
// string round-trip without booting the editor.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'src/screens/bridge_po_screen.dart';
import 'src/screens/editor_shell_screen.dart';
import 'src/state/editor_state.dart';
import 'src/theme/app_theme.dart';

void main() {
  // Wrap the app in a `ProviderScope` so every screen can read
  // Riverpod providers. The `flutter_rust_bridge` library is
  // initialised lazily on first call — no bootstrap needed here.
  runApp(
    const ProviderScope(
      child: ZentrixApp(),
    ),
  );
}

class ZentrixApp extends ConsumerWidget {
  const ZentrixApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // `themeMode` lives in the editor provider; watching it lets
    // the whole app re-skin when the user toggles dark/light.
    final themeMode = ref.watch(editorProvider.select((s) => s.themeMode));

    return MaterialApp(
      title: 'Zentrix Studio',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      // The editor shell is the home. The PoC screen stays as a
      // named route for diagnostics.
      home: const EditorShellScreen(),
      routes: {
        '/diagnostics': (_) => const BridgePoCScreen(),
      },
    );
  }
}
