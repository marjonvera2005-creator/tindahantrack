import 'package:flutter/material.dart';

import '../constants/app_strings.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'app_button.dart';

/// Section title with an optional "See all" link on the right.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this._actionLabel,
    this.onAction,
  });

  final String title;
  final String? _actionLabel;
  String get actionLabel => _actionLabel ?? AppStrings.seeAll;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: AppSpacing.screen, right: 4),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: AppTypography.heading),
            ),
          ),
          if (onAction != null)
            AppButton.text(label: actionLabel, onPressed: onAction),
        ],
      ),
    );
  }
}
