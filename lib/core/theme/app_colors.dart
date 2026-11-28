import 'package:flutter/material.dart';

/// Color tokens for TindahanTrack (dark, black and orange).
///
/// Two layers:
/// 1. Primitives: raw brand and neutral values. Never use these in widgets.
/// 2. Semantic roles: what a color is FOR. Widgets use only these.
///
/// Contrast: orange is a fill or an accent on black; text on an orange
/// fill uses [onActionPrimary] (near-black). Light text on dark surfaces.
abstract final class AppColors {
  // ---------------------------------------------------------------------------
  // Primitives (Phase 22: black and orange "night market" look).
  // The old names are kept so every screen follows the new look:
  //   mustard -> orange fills, green -> orange accents on black,
  //   warm white / white -> near-black surfaces, ink -> light text.
  // ---------------------------------------------------------------------------
  static const Color mustard500 = Color(0xFFFF9A1F); // orange fill
  static const Color mustard100 = Color(0xFF3A230B); // selected (dark orange)

  static const Color green900 = Color(0xFF1C0E00); // dark ink on orange
  static const Color green700 = Color(0xFFFFA940); // orange accent on black
  static const Color green50 = Color(0xFF2A1A0B); // dark orange tint

  static const Color black = Color(0xFF080605); // screen background
  static const Color night = Color(0xFF15100B); // cards, sheets, inputs
  static const Color nightRaised = Color(0xFF221810); // snackbars, menus

  static const Color warmWhite = black;
  static const Color white = Color(0xFFFFFFFF);

  static const Color ink900 = Color(0xFFFFF5E8); // main text
  static const Color ink600 = Color(0xFFC4B3A0); // secondary text
  static const Color line200 = Color(0xFF5A3A16); // orange-brown border

  static const Color red600 = Color(0xFFFF5A4A);
  static const Color red50 = Color(0xFF3A1210);

  static const Color orange600 = Color(0xFFFFB020);
  static const Color orange700 = Color(0xFFFFC452);
  static const Color orange50 = Color(0xFF392507);

  static const Color okGreen600 = Color(0xFF3DDC84);
  static const Color okGreen700 = Color(0xFF6BE7A2);
  static const Color okGreen50 = Color(0xFF0F2E1C);

  // ---------------------------------------------------------------------------
  // Semantic roles
  // ---------------------------------------------------------------------------

  /// Background of every screen.
  static const Color bgApp = black;

  /// Cards, sheets, inputs.
  static const Color surface = night;

  /// App bars and the bottom navigation bar.
  static const Color bgHeader = black;

  /// Text and icons placed on [bgHeader].
  static const Color onHeader = white;

  /// Unselected navigation icons and labels on [bgHeader].
  static const Color onHeaderMuted = Color(0xB3FFFFFF); // white at 70%

  /// The single main action on a screen (fill only).
  static const Color actionPrimary = mustard500;

  /// Second stop of the glowing orange gradient on main buttons.
  static const Color actionPrimaryDeep = Color(0xFFFF6A00);

  /// Label and icon color on [actionPrimary].
  static const Color onActionPrimary = green900;

  /// Secondary actions: outline and text.
  static const Color actionSecondary = green700;

  /// Selected chips and segments.
  static const Color selectedTint = mustard100;

  static const Color textPrimary = ink900;
  static const Color textSecondary = ink600;
  static const Color border = line200;
  static const Color disabledFill = Color(0xFF2A221B);
  static const Color disabledText = Color(0xFF8A7B6C);

  /// The orange edge glow around cards.
  static const Color glow = Color(0x66FF8A00);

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
  static const Color skeleton = Color(0xFF2A2018);

  /// Shadow for sheets and dialogs: a soft orange glow.
  static const Color shadow = Color(0x40FF7A00);
}
