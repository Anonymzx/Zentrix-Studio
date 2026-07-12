# Bridge API — Phase 1

The Phase-1 surface is intentionally tiny: one function.

| Rust                                   | Dart                                  | Returns     |
|----------------------------------------|---------------------------------------|-------------|
| `bridge::bridge_get_engine_info()`     | `RustLib.bridgeGetEngineInfo()`       | `String`    |

## `bridge_get_engine_info`

- **Purpose:** Prove the FFI pipeline works end-to-end.
- **Rust side (`zentrix_core/src/bridge.rs`):** delegates to
  `zentrix_core::get_engine_info()`.
- **Dart side:** `Future<String>` — rendered in the PoC screen.
- **Errors:** none. (Deliberate — keeps the PoC simple.)
- **Future:** in Phase 3 this will be replaced by a richer
  `EngineCapabilities` struct (version, GPU adapter, supported codecs).
