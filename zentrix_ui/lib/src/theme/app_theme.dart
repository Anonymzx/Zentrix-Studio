// Visual theme for Zentrix Studio.
//
// Phase 2 ships a polished dark-by-default Material 3 theme tuned for
// a video editor: deep neutrals for the chrome, an electric-violet
// accent for active states, and a small spacing/radius token system
// the rest of the app reuses. Light mode is left as a one-liner
// placeholder — Phase 3 will tune the contrast.
//
// All consumers should pull from `AppTheme.of(context)` rather than
// hard-coding colours or sizes; that way Phase 3+ can re-skin the
// whole app in a single edit.

import 'package:flutter/material.dart';

/// Brand seed colour — used to derive the Material 3 `ColorScheme`.
///
/// Electric violet sits in the long-wavelength end of the spectrum
/// where the human eye is least sensitive, so it draws attention
/// without straining the eye during long editing sessions.
const Color kBrandSeed = Color(0xFF7C4DFF);

/// Spacing tokens. Stick to these instead of magic numbers so the
/// grid stays consistent across the app.
abstract final class Spacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;
}

/// Corner-radius tokens.
abstract final class Radii {
  static const double s = 4;
  static const double m = 8;
  static const double l = 12;
  static const double xl = 20;
}

/// Surface colours that are *not* in the Material `ColorScheme` (so
/// we have to spell them out by hand). Kept here so Phase 3+ can
/// tune them in one place.
abstract final class Surfaces {
  /// Background of the editor chrome (panels, app bar, timeline).
  static const Color editorBackground = Color(0xFF15151A);

  /// Surface inside panels — slightly lighter than the editor bg.
  static const Color panel = Color(0xFF1E1E25);

  /// Surface for the timeline tracks.
  static const Color track = Color(0xFF262630);

  /// Subtle border / divider colour.
  static const Color divider = Color(0xFF2E2E3A);

  /// Foreground for muted text (captions, hints, secondary info).
  static const Color textMuted = Color(0xFF9A9AA8);
}

class AppTheme {
  AppTheme._();

  /// Light-mode stub — full light theme is a Phase 3 deliverable.
  /// Kept so callers that flip `themeMode` don't crash.
  static ThemeData light() => ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: kBrandSeed,
          brightness: Brightness.light,
        ),
      );

  /// Dark theme — the default and the only fully-tuned variant in
  /// Phase 2. The structure mirrors the editor surface hierarchy
  /// (`editorBackground` > `panel` > `track`).
  static ThemeData dark() {
    final base = ColorScheme.fromSeed(
      seedColor: kBrandSeed,
      brightness: Brightness.dark,
    ).copyWith(
      surface: Surfaces.editorBackground,
      surfaceContainerHighest: Surfaces.panel,
      primary: kBrandSeed,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: base,
      scaffoldBackgroundColor: Surfaces.editorBackground,
      canvasColor: Surfaces.editorBackground,
      dividerColor: Surfaces.divider,
      appBarTheme: const AppBarTheme(
        backgroundColor: Surfaces.editorBackground,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
      iconTheme: const IconThemeData(color: Colors.white70, size: 20),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: kBrandSeed,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(
            horizontal: Spacing.l,
            vertical: Spacing.s,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.m),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: Colors.white),
      ),
      cardTheme: CardThemeData(
        color: Surfaces.panel,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.m),
        ),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: Colors.white,
        unselectedLabelColor: Surfaces.textMuted,
        indicatorColor: kBrandSeed,
        dividerColor: Surfaces.divider,
        labelStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        unselectedLabelStyle: TextStyle(fontSize: 12),
        overlayColor: WidgetStatePropertyAll(Color(0x14FFFFFF)),
      ),
      textTheme: _textTheme(base),
    );
  }

  /// Typography scale. Phase 2 ships a minimal set; Phase 3 expands
  /// it (display sizes for the preview frame counter, etc.).
  static TextTheme _textTheme(ColorScheme base) => TextTheme(
        headlineMedium: const TextStyle(
          color: Colors.white,
          fontSize: 22,
          fontWeight: FontWeight.w600,
        ),
        titleMedium: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        bodyMedium: const TextStyle(color: Colors.white, fontSize: 13),
        bodySmall: const TextStyle(color: Surfaces.textMuted, fontSize: 12),
        labelSmall: const TextStyle(
          color: Surfaces.textMuted,
          fontSize: 11,
          letterSpacing: 0.4,
        ),
      );
}
