import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Text styles for TindahanTrack (font: Figtree, bundled in assets/fonts).
///
/// Use [numeric] for every money and quantity value so digits line up.
abstract final class AppTypography {
  static const String fontFamily = 'Figtree';

  static const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

  /// Today's sales amount and other hero numbers.
  static const TextStyle display = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    height: 38 / 32,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    letterSpacing: -0.5,
  );

  /// Screen titles.
  static const TextStyle title = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22,
    height: 28 / 22,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  /// Section headers, sheet titles.
  static const TextStyle heading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 18,
    height: 24 / 18,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  /// Default text.
  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
  );

  /// Product names, amounts in lists.
  static const TextStyle bodyStrong = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  /// Chips, badges, field labels.
  static const TextStyle label = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  /// Button labels.
  static const TextStyle button = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    height: 20 / 16,
    fontWeight: FontWeight.w600,
  );

  /// Timestamps, helper text. Smallest size allowed in the app.
  static const TextStyle caption = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
  );

  /// Returns [style] with tabular (fixed-width) digits.
  static TextStyle numeric(TextStyle style) =>
      style.copyWith(fontFeatures: _tabular);

  /// Material text theme mapped onto the scale above.
  static TextTheme textTheme() => TextTheme(
        displaySmall: display,
        headlineSmall: title,
        titleLarge: title,
        titleMedium: heading,
        titleSmall: label,
        bodyLarge: body,
        bodyMedium: body,
        bodySmall: caption,
        labelLarge: button,
        labelMedium: label.copyWith(fontSize: 13, height: 18 / 13),
        labelSmall: caption.copyWith(fontWeight: FontWeight.w500),
      );
}
