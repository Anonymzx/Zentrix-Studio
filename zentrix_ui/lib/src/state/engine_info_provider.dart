// Riverpod state for the engine-info PoC.
//
// The provider has three states (idle / loading / loaded/error) modelled
// as a sealed class so `switch` exhaustiveness is enforced at compile
// time — adding a new state breaks the UI on purpose, forcing a review.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bridge/bridge.dart';

/// Sealed state hierarchy for the engine-info call.
sealed class EngineInfoState {
  const EngineInfoState();
}

class EngineInfoIdle extends EngineInfoState {
  const EngineInfoIdle();
}

class EngineInfoLoading extends EngineInfoState {
  const EngineInfoLoading();
}

class EngineInfoLoaded extends EngineInfoState {
  final String info;
  const EngineInfoLoaded(this.info);
}

class EngineInfoError extends EngineInfoState {
  final String message;
  const EngineInfoError(this.message);
}

/// Notifier that calls the FFI bridge. The generated binding is
/// `bridge.bridgeGetEngineInfo()` — a `Future<String>`.
///
/// We don't initialise the FFI library in main(); `flutter_rust_bridge`
/// handles lazy init on first call. That keeps the cold-start path
/// free of async work, so the first frame paints instantly.
class EngineInfoNotifier extends Notifier<EngineInfoState> {
  @override
  EngineInfoState build() => const EngineInfoIdle();

  /// Calls Rust. Sets `loading` while in flight, then `loaded` or
  /// `error`. Safe to call multiple times — the prior value is
  /// discarded, not chained.
  Future<void> fetchInfo() async {
    state = const EngineInfoLoading();
    try {
      final info = await rustLib.bridgeGetEngineInfo();
      state = EngineInfoLoaded(info);
    } catch (e) {
      // The generated bridge throws a `PlatformException` or a custom
      // `BridgeError`; we only care about the message for the UI.
      state = EngineInfoError(e.toString());
    }
  }
}

/// Singleton provider. The `keepAlive` is implicit because the
/// `Notifier` lives in a `ProviderScope` at app root.
final engineInfoProvider =
    NotifierProvider<EngineInfoNotifier, EngineInfoState>(
  EngineInfoNotifier.new,
);
