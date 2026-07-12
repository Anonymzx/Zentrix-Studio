// Bridge-backed provider for the preview-canvas background colour.
//
// This is the Phase-2 "complex-data" bridge call: the Rust core
// returns a 4-byte RGBA tuple and the UI uses it to set the centre
// panel's background. We model it as a sealed state machine (idle →
// loading → loaded / error) so a failure surfaces clearly in the UI
// instead of silently falling back to a wrong colour.

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bridge/bridge.dart';

/// Sealed state hierarchy for the canvas-colour call.
sealed class CanvasColorState {
  const CanvasColorState();
}

class CanvasColorIdle extends CanvasColorState {
  const CanvasColorIdle();
}

class CanvasColorLoading extends CanvasColorState {
  const CanvasColorLoading();
}

class CanvasColorLoaded extends CanvasColorState {
  /// The colour as a Flutter `Color`, ready to drop into a
  /// `Container.decoration` or `ColorScheme`.
  final Color color;

  /// The raw RGBA bytes the bridge returned. Kept around so the
  /// UI can show the value in a debug overlay if needed.
  final Uint8List rgba;

  const CanvasColorLoaded(this.color, this.rgba);
}

class CanvasColorError extends CanvasColorState {
  final String message;
  const CanvasColorError(this.message);
}

/// Notifier that calls the FFI bridge. Same pattern as the
/// `EngineInfoNotifier`: lazy, idempotent, state-machine-driven.
class CanvasColorNotifier extends Notifier<CanvasColorState> {
  @override
  CanvasColorState build() => const CanvasColorIdle();

  /// Calls Rust. Sets `loading` while in flight, then `loaded` or
  /// `error`. Safe to call multiple times.
  Future<void> fetchColor() async {
    state = const CanvasColorLoading();
    try {
      final bytes = await rustLib.bridgeGetDefaultCanvasColor();
      if (bytes.length != 4) {
        state = CanvasColorError(
          'Expected 4 RGBA bytes, got ${bytes.length}',
        );
        return;
      }
      final color = Color.fromARGB(bytes[3], bytes[0], bytes[1], bytes[2]);
      state = CanvasColorLoaded(color, bytes);
    } catch (e) {
      state = CanvasColorError(e.toString());
    }
  }

  /// Synchronous fallback used by the preview canvas before the
  /// bridge has resolved. Matches the Phase-2 hard-coded value in
  /// `bridge.dart`; if the bridge ever returns a different default
  /// the loaded state takes over and the UI rebuilds.
  static const Color fallbackColor = Color.fromARGB(255, 30, 30, 30);
}

final canvasColorProvider =
    NotifierProvider<CanvasColorNotifier, CanvasColorState>(
  CanvasColorNotifier.new,
);
