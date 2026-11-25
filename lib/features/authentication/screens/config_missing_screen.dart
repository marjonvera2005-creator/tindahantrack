import 'package:flutter/material.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';

/// Developer screen shown when the app was built without valid Supabase
/// settings (or with a forbidden secret key). Owners never see this in a
/// correctly built APK.
class ConfigMissingScreen extends StatelessWidget {
  const ConfigMissingScreen({super.key, required this.problem});

  final String problem;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.configMissingTitle)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        children: [
          const Icon(AppIcons.warningCircle, size: 40, color: AppColors.danger),
          const SizedBox(height: AppSpacing.lg),
          Text(problem, style: AppTypography.heading),
          const SizedBox(height: AppSpacing.md),
          SelectableText(
            AppStrings.configMissingMessage,
            style: AppTypography.body,
          ),
        ],
      ),
    );
  }
}
