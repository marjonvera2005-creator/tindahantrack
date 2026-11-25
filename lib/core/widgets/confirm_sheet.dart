import 'package:flutter/material.dart';

import '../constants/app_strings.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'app_button.dart';

/// Bottom sheet that restates an action in a full sentence before it happens.
///
/// Returns true only if the owner tapped the confirm button.
/// Dismissing (back button, swipe down, tap outside) returns false.
abstract final class ConfirmSheet {
  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    String? cancelLabel,
    bool isDanger = false,
    Widget? details,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xxl,
            0,
            AppSpacing.xxl,
            AppSpacing.xxl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: AppTypography.heading),
              const SizedBox(height: AppSpacing.sm),
              Text(message, style: AppTypography.body),
              if (details != null) ...[
                const SizedBox(height: AppSpacing.lg),
                details,
              ],
              const SizedBox(height: AppSpacing.xxl),
              if (isDanger)
                AppButton.danger(
                  label: confirmLabel,
                  onPressed: () => Navigator.of(sheetContext).pop(true),
                )
              else
                AppButton.primary(
                  label: confirmLabel,
                  onPressed: () => Navigator.of(sheetContext).pop(true),
                ),
              const SizedBox(height: AppSpacing.sm),
              AppButton.text(
                label: cancelLabel ?? AppStrings.cancel,
                expand: true,
                large: true,
                onPressed: () => Navigator.of(sheetContext).pop(false),
              ),
            ],
          ),
        ),
      ),
    );
    return result ?? false;
  }
}
