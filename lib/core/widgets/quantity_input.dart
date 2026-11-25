import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tindahantrack/core/theme/app_icons.dart';

import '../../models/enums.dart';
import '../constants/app_constants.dart';
import '../constants/app_strings.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/quantity.dart';
import 'field_shell.dart';

/// Large quantity field with minus and plus buttons on each side.
///
/// The parent owns [controller] and validates with `Quantity.parse`.
/// The decimal key appears only for weight units (kg, g).
class QuantityInput extends StatelessWidget {
  const QuantityInput({
    super.key,
    required this.label,
    required this.controller,
    required this.unit,
    this.onChanged,
    this.errorText,
    this.helperText,
    this.isRequired = true,
    this.autofocus = false,
    this.textInputAction = TextInputAction.done,
  });

  final String label;
  final TextEditingController controller;
  final ProductUnit unit;
  final ValueChanged<String>? onChanged;
  final String? errorText;
  final String? helperText;
  final bool isRequired;
  final bool autofocus;
  final TextInputAction textInputAction;

  void _step(int direction) {
    final current =
        Quantity.parse(controller.text, unit, allowZero: true).value ?? 0;
    final next = (current + direction * AppConstants.milliPerUnit)
        .clamp(0, AppConstants.maxQuantityMilli);
    final text = Quantity.toInputString(next);
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    onChanged?.call(text);
  }

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null && errorText!.isNotEmpty;
    final pattern =
        unit.allowsDecimal ? RegExp(r'^\d*\.?\d{0,3}$') : RegExp(r'^\d*$');

    return FieldShell(
      label: label,
      helperText: helperText,
      errorText: errorText,
      isRequired: isRequired,
      child: Row(
        children: [
          _StepButton(
            icon: AppIcons.minus,
            semanticLabel: AppStrings.decrease,
            onTap: () => _step(-1),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: TextField(
              controller: controller,
              autofocus: autofocus,
              textAlign: TextAlign.center,
              textInputAction: textInputAction,
              style: AppTypography.numeric(AppTypography.heading)
                  .copyWith(fontSize: 20),
              keyboardType: TextInputType.numberWithOptions(
                decimal: unit.allowsDecimal,
              ),
              inputFormatters: [
                TextInputFormatter.withFunction(
                  (oldValue, newValue) =>
                      pattern.hasMatch(newValue.text) ? newValue : oldValue,
                ),
              ],
              decoration: appInputDecoration(
                hasError: hasError,
                hintText: '0',
                suffixText: unit.plural,
              ),
              onChanged: onChanged,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          _StepButton(
            icon: AppIcons.plus,
            semanticLabel: AppStrings.increase,
            onTap: () => _step(1),
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: AppSizes.buttonLarge,
      child: IconButton.outlined(
        onPressed: onTap,
        tooltip: semanticLabel,
        icon: Icon(icon, size: AppSizes.icon),
        style: IconButton.styleFrom(
          foregroundColor: AppColors.actionSecondary,
          side: const BorderSide(color: AppColors.border),
          backgroundColor: AppColors.surface,
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadius.controlAll,
          ),
        ),
      ),
    );
  }
}
