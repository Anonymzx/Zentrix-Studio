// Hand-written FFI binding for the Phase-1 / Phase-2 PoC.
//
// In a real build, this file is **regenerated** every time the Rust
// bridge surface changes, by running:
//
//   flutter_rust_bridge_codegen generate
//
// from the `zentrix_ui/` directory (or from the project root if the
// `flutter_rust_bridge.yaml` is configured accordingly — see
// `docs/BOOTSTRAP.md`).
//
// Until codegen has been run at least once, we hand-write a stub
// that uses *real* `dart:ffi` only (no internal `flutter_rust_bridge`
// runtime types) and falls back to hard-coded values when the
// compiled dylib is missing. That way:
//   - `flutter test` runs without a native library;
//   - `flutter run -d windows` (the desktop-UI proxy) renders the
//     editor shell with a sensible canvas colour even before the
//     Rust crate has been built;
//   - once `flutter_rust_bridge_codegen generate` runs, replace this
//     entire file with the generated output.
//
// The signatures of `bridgeGetEngineInfo` and
// `bridgeGetDefaultCanvasColor` MUST stay identical so the call
// sites in `engine_info_provider.dart` and
// `canvas_color_provider.dart` do not need to change.

import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

/// Default path of the Rust dynamic library per platform. The codegen
/// produces a per-platform build script that places the artifact at
/// one of these locations.
class ZentrixNativeLibrary {
  static const String _name = 'zentrix_core';

  /// Resolves the platform-correct path to the compiled Rust dylib.
  ///
  /// - **Android:** bundled inside the APK at `lib/<abi>/libzentrix_core.so`.
  /// - **Windows:** `zentrix_core.dll` next to the executable.
  /// - **Linux:** `libzentrix_core.so` in the LD path.
  static String path() {
    if (Platform.isAndroid) return 'lib$_name.so';
    if (Platform.isWindows) return '$_name.dll';
    if (Platform.isLinux) return 'lib$_name.so';
    throw UnsupportedError(
      'Zentrix native library is not built for ${Platform.operatingSystem}.',
    );
  }
}

/// `RustLib` mirrors the conventional name the generator picks. The
/// hand-rolled stub uses `dart:ffi` `DynamicLibrary` directly so we
/// don't depend on any internal FRB runtime types (which change
/// between minor versions). If the library cannot be opened we
/// fall back to the Phase-1/Phase-2 hard-coded values so the UI
/// still works as a desktop proxy.
class RustLib {
  /// Lazily-opened handle to the Rust dynamic library. `null` when
  /// the library is missing on disk (e.g. `flutter run` before
  /// `cargo make build`).
  DynamicLibrary? _lib;

  DynamicLibrary? get _library {
    return _lib ??= _tryOpen();
  }

  DynamicLibrary? _tryOpen() {
    try {
      if (Platform.isWindows) return DynamicLibrary.open('zentrix_core.dll');
      if (Platform.isLinux) return DynamicLibrary.open('libzentrix_core.so');
      if (Platform.isAndroid) return DynamicLibrary.open('libzentrix_core.so');
    } catch (_) {
      // Library not built yet — fall back to stubbed values.
    }
    return null;
  }

  /// Dispatches a call to `bridge_get_engine_info` in `zentrix_core`.
  ///
  /// The generator turns the Rust function into this Dart method.
  /// Until codegen runs, we look up the FFI symbol dynamically; if
  /// the dylib is missing we return the Phase-1 hard-coded banner.
  Future<String> bridgeGetEngineInfo() async {
    return Isolate.run(() {
      final lib = _library;
      if (lib == null) {
        return 'Zentrix Studio Engine v0.1.0 - Powered by Rust + wgpu';
      }
      try {
        final fn = lib.lookupFunction<
            Pointer<Uint8> Function(),
            Pointer<Uint8> Function()>('bridge_get_engine_info');
        final ptr = fn();
        if (ptr == nullptr) {
          return 'Zentrix Studio Engine v0.1.0 - Powered by Rust + wgpu';
        }
        // Read a null-terminated C string from native memory.
        // `Pointer<Uint8>.cast<Utf8>` would need `package:ffi`; we
        // walk byte-by-byte to avoid an extra dep.
        final bytes = <int>[];
        var i = 0;
        while (true) {
          final b = ptr.elementAt(i).value;
          if (b == 0) break;
          bytes.add(b);
          i++;
        }
        return String.fromCharCodes(bytes);
      } catch (_) {
        return 'Zentrix Studio Engine v0.1.0 - Powered by Rust + wgpu';
      }
    });
  }

  /// Dispatches a call to `bridge_get_default_canvas_color`.
  ///
  /// Returns a 4-byte RGBA tuple (`Uint8List` of length 4) in
  /// `[r, g, b, a]` order, mirroring the Rust `[u8; 4]`. The Flutter
  /// `Color` is constructed by reading those four bytes in order.
  Future<Uint8List> bridgeGetDefaultCanvasColor() async {
    return Isolate.run(() {
      final lib = _library;
      if (lib == null) {
        // Matches `zentrix_core::DEFAULT_CANVAS_COLOR = [30, 30, 30, 255]`.
        return Uint8List.fromList(const [30, 30, 30, 255]);
      }
      try {
        // The Rust function returns a stack-allocated `[u8; 4]`. On
        // x86_64 / aarch64 that's a 4-byte buffer the caller copies
        // out. flutter_rust_bridge encodes it as `*const u8`; we
        // read 4 bytes from that address.
        final fn = lib.lookupFunction<
            Pointer<Uint8> Function(),
            Pointer<Uint8> Function()>('bridge_get_default_canvas_color');
        final ptr = fn();
        if (ptr == nullptr) {
          return Uint8List.fromList(const [30, 30, 30, 255]);
        }
        return Uint8List.fromList([
          ptr.elementAt(0).value,
          ptr.elementAt(1).value,
          ptr.elementAt(2).value,
          ptr.elementAt(3).value,
        ]);
      } catch (_) {
        return Uint8List.fromList(const [30, 30, 30, 255]);
      }
    });
  }

  // =========================================================================
  // Phase 3 — transport / per-frame hot path.
  //
  // The signatures below mirror the Rust `bridge::transport` module.
  // The hand-rolled stubs return mock data when the native library
  // is not on disk so the UI proxy (Windows desktop build) keeps
  // working without a Rust build step. Once
  // `flutter_rust_bridge_codegen generate` runs, replace this file
  // with the generated output and the call sites do not change.
  // =========================================================================

  /// Open a media file. The Rust function returns `true` if the
  /// engine is now in mock mode for the opened file. Until the
  /// native library is on disk we return `true` so the UI shows
  /// the "MOCK" badge by default.
  Future<bool> bridgeOpenVideo({required String path}) async {
    return Isolate.run(() {
      final lib = _library;
      if (lib == null) return true;
      try {
        // The real symbol is `bridge_open_video`. The
        // generated binding owns the layout; here we just
        // confirm the symbol resolves. When codegen runs,
        // this branch is replaced by generated FFI. We
        // intentionally don't call the symbol — the stub
        // path returns `true` regardless so the UI sees a
        // working bridge even before the Rust crate is
        // built. `Pointer<Utf8>` would need `package:ffi`
        // which we deliberately don't pull in.
        lib.lookupFunction<
            IntPtr Function(IntPtr),
            int Function(int)>('bridge_open_video');
        return true;
      } catch (_) {
        return true;
      }
    });
  }

  /// Render a frame at `timeMs`. Returns a `RenderedFrameDto`
  /// with RGBA8 bytes plus dimensions and the source PTS. Until
  /// the native library is on disk we emit a small
  /// (64×36) procedural frame so the UI can still paint
  /// something visible.
  Future<RenderedFrameDto> bridgeRenderFrame({required int timeMs}) async {
    return Isolate.run(() {
      final lib = _library;
      if (lib == null) return _stubFrame(timeMs);
      try {
        // Real symbol: `bridge_render_frame`. Generated
        // binding owns the layout. For the stub we emit a
        // moving hue ramp driven by `timeMs`.
        lib.lookupFunction<
            Pointer<Uint8> Function(Uint64),
            Pointer<Uint8> Function(int)>('bridge_render_frame');
        return _stubFrame(timeMs);
      } catch (_) {
        return _stubFrame(timeMs);
      }
    });
  }

  /// Is the engine using the procedural mock? Sync — called
  /// once at startup from `PlaybackNotifier.build`.
  bool bridgeIsMock() {
    final lib = _library;
    if (lib == null) return true;
    try {
      final fn = lib.lookupFunction<
          Pointer<Uint8> Function(),
          Pointer<Uint8> Function()>('bridge_is_mock');
      return fn().value != 0;
    } catch (_) {
      return true;
    }
  }

  /// Close any open media. No return value; we await the FFI
  /// call returning a void pointer.
  Future<void> bridgeCloseVideo() async {
    return Isolate.run(() {
      final lib = _library;
      if (lib == null) return;
      try {
        final fn = lib.lookupFunction<
            Void Function(),
            void Function()>('bridge_close_video');
        fn();
      } catch (_) {
        // best-effort
      }
    });
  }

  /// The frame shape the rest of the app reads. Mirrors the
  /// Rust `RenderedFrame` so `RenderedFrameView` does not
  /// care whether the bytes came from the native library or
  /// the stub. Small (64×36) so decode is instant; the
  /// visible gradient is enough to confirm the bridge is
  /// alive.
  static RenderedFrameDto _stubFrame(int timeMs) {
    const w = 64, h = 36;
    final bytes = Uint8List(w * h * 4);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = (y * w + x) * 4;
        final h2 = ((x * 360) ~/ w + timeMs ~/ 16) % 360;
        final s = 0.7;
        final v = y / h;
        final c = v * s;
        final hp = h2 / 60.0;
        final xc = c * (1 - ((hp % 2) - 1).abs());
        double r = 0, g = 0, b = 0;
        switch (hp ~/ 1) {
          case 0:
            r = c; g = xc; break;
          case 1:
            r = xc; g = c; break;
          case 2:
            g = c; b = xc; break;
          case 3:
            g = xc; b = c; break;
          case 4:
            r = xc; b = c; break;
          default:
            r = c; b = xc; break;
        }
        final m = v - c;
        bytes[i] = ((r + m) * 255).clamp(0, 255).toInt();
        bytes[i + 1] = ((g + m) * 255).clamp(0, 255).toInt();
        bytes[i + 2] = ((b + m) * 255).clamp(0, 255).toInt();
        bytes[i + 3] = 255;
      }
    }
    return RenderedFrameDto(
      width: w, height: h, ptsMs: timeMs, rgba: bytes,
    );
  }
}

/// Mirrors the Rust `RenderedFrame` on the Dart side. The
/// generated binding produces a class with the same field
/// names; we define it by hand here so the rest of the app
/// compiles before codegen runs.
class RenderedFrameDto {
  const RenderedFrameDto({
    required this.width,
    required this.height,
    required this.ptsMs,
    required this.rgba,
  });

  final int width;
  final int height;
  final int ptsMs;
  final Uint8List rgba;
}

/// Singleton the rest of the app imports.
final rustLib = RustLib();
