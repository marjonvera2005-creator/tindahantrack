import 'package:flutter/material.dart';

import '../constants/app_strings.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

enum AppButtonVariant { primary, secondary, danger, text }

/// The only button used in the app.
///
/// - primary: mustard fill, dark green label. One per screen.
/// - secondary: green outline.
/// - danger: red fill. Only inside confirmations.
/// - text: no border, green label.
///
/// While [isLoading] is true the button shows a spinner, keeps its colors and
/// ignores taps, so a sale or restock cannot be saved twice by double tapping.
class AppButton extends StatefulWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.icon,
    this.isLoading = false,
    this.expand = true,
    this.large = true,
  });

  const AppButton.primary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.expand = true,
    this.large = true,
  }) : variant = AppButtonVariant.primary;

  const AppButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.expand = true,
    this.large = false,
  }) : variant = AppButtonVariant.secondary;

  const AppButton.danger({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.expand = true,
    this.large = true,
  }) : variant = AppButtonVariant.danger;

  const AppButton.text({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.expand = false,
    this.large = false,
  }) : variant = AppButtonVariant.text;

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final IconData? icon;
  final bool isLoading;

  /// Full width when true.
  final bool expand;

  /// 56 dp when true, 48 dp when false.
  final bool large;

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.isLoading;

  void _setPressed(bool value) {
    if (_pressed != value && mounted) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final height = widget.large ? AppSizes.buttonLarge : AppSizes.buttonMedium;
    final minSize = Size(widget.expand ? double.infinity : 64, height);
    final colors = _colors(widget.variant);
    final onTap = _enabled ? widget.onPressed : null;

    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.isLoading)
          SizedBox.square(
            dimension: AppSizes.iconSmall,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: colors.foreground,
            ),
          )
        else if (widget.icon != null)
          Icon(widget.icon, size: AppSizes.iconSmall),
        if (widget.isLoading || widget.icon != null)
          const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );

    const shape = RoundedRectangleBorder(borderRadius: AppRadius.controlAll);
    // Loading keeps the normal colors; only a real disabled state goes grey.
    final disabledBg =
        widget.isLoading ? colors.background : AppColors.disabledFill;
    final disabledFg =
        widget.isLoading ? colors.foreground : AppColors.disabledText;

    final Widget button = switch (widget.variant) {
      AppButtonVariant.primary || AppButtonVariant.danger => FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            backgroundColor: colors.background,
            foregroundColor: colors.foreground,
            disabledBackgroundColor: disabledBg,
            disabledForegroundColor: disabledFg,
            minimumSize: minSize,
            textStyle: AppTypography.button,
            shape: shape,
          ),
          child: child,
        ),
      AppButtonVariant.secondary => OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            foregroundColor: colors.foreground,
            disabledForegroundColor: disabledFg,
            minimumSize: minSize,
            textStyle: AppTypography.button,
            shape: shape,
            side: BorderSide(
              color: _enabled || widget.isLoading
                  ? colors.foreground
                  : AppColors.border,
              width: 1.5,
            ),
          ),
          child: child,
        ),
      AppButtonVariant.text => TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            foregroundColor: colors.foreground,
            disabledForegroundColor: disabledFg,
            minimumSize: minSize,
            textStyle: AppTypography.button,
            shape: shape,
          ),
          child: child,
        ),
    };

    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      button: true,
      value: widget.isLoading ? AppStrings.saving : null,
      child: Listener(
        onPointerDown: (_) => _enabled ? _setPressed(true) : null,
        onPointerUp: (_) => _setPressed(false),
        onPointerCancel: (_) => _setPressed(false),
        child: AnimatedScale(
          scale: _pressed ? 0.98 : 1,
          duration: reduceMotion ? Duration.zero : AppDurations.tap,
          curve: Curves.easeOut,
          child: button,
        ),
      ),
    );
  }

  static ({Color background, Color foreground}) _colors(
    AppButtonVariant variant,
  ) =>
      switch (variant) {
        AppButtonVariant.primary => (
            background: AppColors.actionPrimary,
            foreground: AppColors.onActionPrimary,
          ),
        AppButtonVariant.danger => (
            background: AppColors.danger,
            foreground: AppColors.white,
          ),
        AppButtonVariant.secondary || AppButtonVariant.text => (
            background: Colors.transparent,
            foreground: AppColors.actionSecondary,
          ),
      };
}
