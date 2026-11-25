import 'package:flutter/material.dart';

/// Every icon used in the app, in one place.
///
/// Uses Flutter's built-in Material icons (outlined style), so no extra
/// package is needed and nothing is downloaded at runtime.
/// (phosphor_flutter 2.1.0 was dropped: it does not compile on Flutter 3.44.)
abstract final class AppIcons {
  // Navigation
  static const IconData house = Icons.home_outlined;
  static const IconData package = Icons.inventory_2_outlined;
  static const IconData receipt = Icons.receipt_long_outlined;
  static const IconData chartBar = Icons.insert_chart_outlined;
  static const IconData gear = Icons.settings_outlined;

  // Stock status
  static const IconData checkCircle = Icons.check_circle_outline;
  static const IconData warning = Icons.warning_amber_rounded;
  static const IconData xCircle = Icons.cancel_outlined;

  // Sync
  static const IconData cloudCheck = Icons.cloud_done_outlined;
  static const IconData cloudSlash = Icons.cloud_off_outlined;
  static const IconData arrowsClockwise = Icons.sync;

  // General
  static const IconData plus = Icons.add;
  static const IconData minus = Icons.remove;
  static const IconData minusCircle = Icons.remove_circle_outline;
  static const IconData check = Icons.check;
  static const IconData warningCircle = Icons.error_outline;
  static const IconData arrowCounterClockwise = Icons.refresh;
  static const IconData caretRight = Icons.chevron_right;
  static const IconData storefront = Icons.storefront_outlined;
  static const IconData palette = Icons.palette_outlined;

  // Alerts
  static const IconData bell = Icons.notifications_outlined;
  static const IconData bellActive = Icons.notifications_active_outlined;
  static const IconData bellOff = Icons.notifications_off_outlined;
  static const IconData checks = Icons.done_all;
}
