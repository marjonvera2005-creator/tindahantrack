import 'package:flutter/material.dart';
import 'package:tindahantrack/core/theme/app_icons.dart';

import '../../models/enums.dart';
import '../constants/app_strings.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Stock status pill: icon + word + tinted background.
/// Status is never shown by color alone.
class StockBadge extends StatelessWidget {
  const StockBadge({super.key, required this.state});

  final StockState state;

  @override
  Widget build(BuildContext context) {
    final (icon, fg, iconColor, bg) = switch (state) {
      StockState.available => (
          AppIcons.checkCircle,
          AppColors.successText,
          AppColors.success,
          AppColors.successTint,
        ),
      StockState.low => (
          AppIcons.warning,
          AppColors.warningText,
          AppColors.warning,
          AppColors.warningTint,
        ),
      StockState.out => (
          AppIcons.xCircle,
          AppColors.dangerText,
          AppColors.danger,
          AppColors.dangerTint,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm + 2,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(color: bg, borderRadius: AppRadius.pillAll),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: iconColor),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              AppStrings.stockStateLabel(state),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.label.copyWith(fontSize: 13, color: fg),
            ),
          ),
        ],
      ),
    );
  }
}
