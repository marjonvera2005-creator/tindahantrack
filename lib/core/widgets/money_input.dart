import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constants/app_constants.dart';
import '../theme/app_typography.dart';
import 'field_shell.dart';

/// Peso amount field. The parent owns [controller] and validates with
/// `Money.parse`, which converts the text to centavos without decimals math.
class MoneyInput extends StatelessWidget {
  const MoneyInput({
    super.key,
    required this.label,
    required this.controller,
    this.onChanged,
    this.errorText,
    this.helperText,
    this.isRequired = false,
    this.autofocus = false,
    this.textInputAction = TextInputAction.next,
  });

  final String label;
  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final String? errorText;
  final String? helperText;
  final bool isRequired;
  final bool autofocus;
  final TextInputAction textInputAction;

  static final RegExp _allowed = RegExp(r'^\d*\.?\d{0,2}$');

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null && errorText!.isNotEmpty;
    return FieldShell(
      label: label,
      helperText: helperText,
      errorText: errorText,
      isRequired: isRequired,
      child: TextField(
        controller: controller,
        autofocus: autofocus,
        textInputAction: textInputAction,
        style: AppTypography.numeric(AppTypography.body),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          TextInputFormatter.withFunction(
            (oldValue, newValue) =>
                _allowed.hasMatch(newValue.text) ? newValue : oldValue,
          ),
        ],
        decoration: appInputDecoration(
          hasError: hasError,
          hintText: '0.00',
          prefixText: '${AppConstants.currencySymbol} ',
        ),
        onChanged: onChanged,
      ),
    );
  }
}
