import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Standard form layout: label above, field, then error or helper below.
/// Spacing between parts is 8 dp.
class FieldShell extends StatelessWidget {
  const FieldShell({
    super.key,
    required this.label,
    required this.child,
    this.helperText,
    this.errorText,
    this.isRequired = false,
  });

  final String label;
  final Widget child;
  final String? helperText;
  final String? errorText;
  final bool isRequired;

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null && errorText!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text.rich(
          TextSpan(
            text: label,
            children: [
              if (isRequired)
                const TextSpan(
                  text: ' *',
                  style: TextStyle(color: AppColors.danger),
                ),
            ],
          ),
          style: AppTypography.label,
        ),
        const SizedBox(height: AppSpacing.field),
        child,
        if (hasError || helperText != null) ...[
          const SizedBox(height: AppSpacing.field),
          Semantics(
            liveRegion: hasError,
            child: Text(
              hasError ? errorText! : helperText!,
              style: hasError
                  ? AppTypography.caption.copyWith(
                      color: AppColors.dangerText,
                      fontWeight: FontWeight.w600,
                    )
                  : AppTypography.caption,
            ),
          ),
        ],
      ],
    );
  }
}

/// Input decoration that turns the border red without drawing Material's own
/// error text (the error is shown by [FieldShell] instead).
InputDecoration appInputDecoration({
  required bool hasError,
  String? hintText,
  String? prefixText,
  String? suffixText,
}) {
  return InputDecoration(
    hintText: hintText,
    prefixText: prefixText,
    suffixText: suffixText,
    error: hasError ? const SizedBox.shrink() : null,
  );
}
