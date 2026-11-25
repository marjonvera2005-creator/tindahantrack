import 'package:flutter/material.dart';
import 'package:tindahantrack/core/theme/app_icons.dart';

import '../constants/app_strings.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'app_button.dart';

/// Shown when loading data fails. Plain message first; technical details are
/// hidden behind "Show details" so they can be read out when asking for help.
class ErrorState extends StatefulWidget {
  const ErrorState({
    super.key,
    this._title,
    this._message,
    this.details,
    this.onRetry,
  });

  final String? _title;
  final String? _message;

  String get title => _title ?? AppStrings.genericErrorTitle;
  String get message => _message ?? AppStrings.genericErrorMessage;
  final String? details;
  final VoidCallback? onRetry;

  @override
  State<ErrorState> createState() => _ErrorStateState();
}

class _ErrorStateState extends State<ErrorState> {
  bool _showDetails = false;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: AppColors.dangerTint,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  AppIcons.warningCircle,
                  size: 32,
                  color: AppColors.danger,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                widget.title,
                textAlign: TextAlign.center,
                style: AppTypography.heading,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                widget.message,
                textAlign: TextAlign.center,
                style: AppTypography.body.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              if (widget.onRetry != null) ...[
                const SizedBox(height: AppSpacing.xxl),
                AppButton.secondary(
                  label: AppStrings.tryAgain,
                  icon: AppIcons.arrowCounterClockwise,
                  onPressed: widget.onRetry,
                  expand: false,
                ),
              ],
              if (widget.details != null) ...[
                const SizedBox(height: AppSpacing.sm),
                AppButton.text(
                  label: _showDetails
                      ? AppStrings.hideDetails
                      : AppStrings.showDetails,
                  onPressed: () =>
                      setState(() => _showDetails = !_showDetails),
                ),
                if (_showDetails)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: const BoxDecoration(
                      color: AppColors.warmWhite,
                      borderRadius: AppRadius.controlAll,
                      border: Border.fromBorderSide(
                        BorderSide(color: AppColors.border),
                      ),
                    ),
                    child: SelectableText(
                      widget.details!,
                      style: AppTypography.caption,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
