// Phase-1 PoC screen: a button that calls the Rust bridge and shows
// the result. This is the *only* runtime proof that the FFI pipeline
// is wired up correctly. Once Phase 2 lands, this screen will be
// moved under a "Diagnostics" menu.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/engine_info_provider.dart';

/// Screen that proves the Rust ↔ Flutter bridge works end-to-end.
///
/// Flow:
///   1. User taps the button.
///   2. The provider's `ref.read` calls into the FFI binding.
///   3. The Rust function returns a `String`.
///   4. The provider caches it; the UI rebuilds and shows the text.
class BridgePoCScreen extends ConsumerWidget {
  const BridgePoCScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // `watch` so the UI rebuilds when the provider state changes
    // (idle → loading → loaded / error). The provider itself owns
    // the call to the FFI.
    final state = ref.watch(engineInfoProvider);
    final isLoading = state is EngineInfoLoading;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Zentrix Studio — Phase 1 PoC'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.movie_filter_outlined,
                size: 96,
                color: Colors.white70,
              ),
              const SizedBox(height: 16),
              const Text(
                'Rust ↔ Flutter Bridge',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              const Text(
                'Tap the button to call the Rust engine.',
                style: TextStyle(color: Colors.white60),
              ),
              const SizedBox(height: 32),
              FilledButton.icon(
                onPressed: isLoading
                    ? null
                    : () => ref
                        .read(engineInfoProvider.notifier)
                        .fetchInfo(),
                icon: const Icon(Icons.bolt),
                label: const Text('Get Engine Info'),
              ),
              const SizedBox(height: 24),
              _StatusBlock(state: state),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small switch widget that renders one of three messages depending
/// on the provider state. Split out so it can be unit-tested.
class _StatusBlock extends StatelessWidget {
  const _StatusBlock({required this.state});

  final EngineInfoState state;

  @override
  Widget build(BuildContext context) {
    final (text, color, isError) = switch (state) {
      EngineInfoIdle() => (
          'Waiting for tap…',
          Colors.white54,
          false,
        ),
      EngineInfoLoading() => (
          'Calling Rust…',
          Colors.amber,
          false,
        ),
      EngineInfoLoaded(info: final info) => (
          info,
          Colors.greenAccent,
          false,
        ),
      EngineInfoError(message: final msg) => (
          'Error: $msg',
          Colors.redAccent,
          true,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white10,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: SelectableText(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: color,
          fontFamily: 'monospace',
          fontSize: isError ? 14 : 16,
        ),
      ),
    );
  }
}
