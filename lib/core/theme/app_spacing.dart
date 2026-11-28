import 'package:flutter/widgets.dart';

/// Spacing scale. Use these instead of raw numbers.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  /// Left and right padding on every screen.
  static const double screen = 16;

  /// Gap between major sections on a screen.
  static const double section = 24;

  /// Gap between a field label, the field and its helper/error text.
  static const double field = 8;

  static const EdgeInsets screenPadding =
      EdgeInsets.symmetric(horizontal: screen);
}

/// Corner radius lock. No other radii are used in the app.
abstract final class AppRadius {
  /// Buttons and inputs.
  static const double control = 12;

  /// Cards and tiles.
  static const double card = 20;

  /// Top corners of bottom sheets.
  static const double sheet = 24;

  /// Chips and badges (fully rounded).
  static const double pill = 999;

  static const BorderRadius controlAll =
      BorderRadius.all(Radius.circular(control));
  static const BorderRadius cardAll = BorderRadius.all(Radius.circular(card));
  static const BorderRadius pillAll = BorderRadius.all(Radius.circular(pill));
  static const BorderRadius sheetTop =
      BorderRadius.vertical(top: Radius.circular(sheet));
}

/// Fixed component sizes.
abstract final class AppSizes {
  /// Minimum touch target.
  static const double touchTarget = 48;

  /// Primary buttons.
  static const double buttonLarge = 56;

  /// Secondary / compact buttons.
  static const double buttonMedium = 48;

  static const double icon = 24;
  static const double iconSmall = 20;

  static const double navBarHeight = 72;
  static const double listRow = 72;
}

/// Durations. The app keeps motion short and functional.
abstract final class AppDurations {
  static const Duration tap = Duration(milliseconds: 120);
  static const Duration fast = Duration(milliseconds: 150);

  /// Loading placeholders appear only if loading takes longer than this.
  static const Duration skeletonDelay = Duration(milliseconds: 150);

  /// Wait after typing before searching.
  static const Duration searchDebounce = Duration(milliseconds: 250);
}
