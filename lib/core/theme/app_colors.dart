import 'package:flutter/material.dart';

/// Color tokens for TindahanTrack.
///
/// Two layers:
/// 1. Primitives: raw brand and neutral values. Never use these in widgets.
/// 2. Semantic roles: what a color is FOR. Widgets use only these.
///
/// Contrast rules (WCAG AA, checked in docs/PHASE-1-PLAN.md section 4.1):
/// - Mustard is a FILL color only. Never use it for text.
/// - Text on mustard uses [onActionPrimary] (dark green 900).
/// - Status text on tinted badges uses the darker "...Text" tokens.
abstract final class AppColors {
  // ---------------------------------------------------------------------------
  // Primitives
  // ---------------------------------------------------------------------------
  static const Color mustard500 = Color(0xFFD6A928);
  static const Color mustard100 = Color(0xFFF6EBC7);

  static const Color green900 = Color(0xFF0F3324);
  static const Color green700 = Color(0xFF194D35);
  static const Color green50 = Color(0xFFE8F0EB);

  static const Color warmWhite = Color(0xFFFAF8F0);
  static const Color white = Color(0xFFFFFFFF);

  static const Color ink900 = Color(0xFF1F2A24);
  static const Color ink600 = Color(0xFF55625A);
  static const Color line200 = Color(0xFFE4E0D2);

  static const Color red600 = Color(0xFFB3261E);
  static const Color red50 = Color(0xFFFBE9E7);

  static const Color orange600 = Color(0xFFB45309);
  static const Color orange700 = Color(0xFF9A4508);
  static const Color orange50 = Color(0xFFFDEEDC);

  static const Color okGreen600 = Color(0xFF2E7D4F);
  static const Color okGreen700 = Color(0xFF23633E);
  static const Color okGreen50 = Color(0xFFE5F3EA);

  // ---------------------------------------------------------------------------
  // Semantic roles
  // ---------------------------------------------------------------------------

  /// Background of every screen.
  static const Color bgApp = warmWhite;

  /// Cards, sheets, inputs.
  static const Color surface = white;

  /// App bars and the bottom navigation bar.
  static const Color bgHeader = green700;

  /// Text and icons placed on [bgHeader].
  static const Color onHeader = white;

  /// Unselected navigation icons and labels on [bgHeader].
  static const Color onHeaderMuted = Color(0xB8FFFFFF); // white at 72%

  /// The single main action on a screen (fill only).
  static const Color actionPrimary = mustard500;

  /// Label and icon color on [actionPrimary].
  static const Color onActionPrimary = green900;

  /// Secondary actions: outline and text.
  static const Color actionSecondary = green700;

  /// Selected chips and segments.
  static const Color selectedTint = mustard100;

  static const Color textPrimary = ink900;
  static const Color textSecondary = ink600;
  static const Color border = line200;
  static const Color disabledFill = line200;
  static const Color disabledText = ink600;

  // Stock status. Always paired with an icon and a word, never color alone.
  static const Color danger = red600;
  static const Color dangerTint = red50;
  static const Color dangerText = red600;

  static const Color warning = orange600;
  static const Color warningTint = orange50;
  static const Color warningText = orange700;

  static const Color success = okGreen600;
  static const Color successTint = okGreen50;
  static const Color successText = okGreen700;

  /// Placeholder blocks while content loads.
  static const Color skeleton = Color(0xFFEDE9DC);

  /// Soft, green-tinted shadow for sheets and dialogs only.
  static const Color shadow = Color(0x1F0F3324);
}
