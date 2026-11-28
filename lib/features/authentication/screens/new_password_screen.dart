import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/field_shell.dart';
import '../../../providers/auth_provider.dart';
import 'auth_screen.dart';

/// Opened by the "Reset password" link in Supabase's email (Phase 20):
/// choose a new password, then the app signs in.
class NewPasswordScreen extends StatefulWidget {
  const NewPasswordScreen({super.key, required this.onDone});

  /// Called after the new password is saved (closes the sign-in screens).
  final VoidCallback onDone;

  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  final _password = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  bool _show = false;
  String? _passwordError;
  String? _againError;
  String? _problem;

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _passwordError = passwordProblemText(_password.text);
      _againError = _again.text == _password.text
          ? null
          : AppStrings.passwordsDontMatch;
      _problem = null;
    });
    if (_passwordError != null || _againError != null) return;
    setState(() => _busy = true);
    final failure =
        await context.read<AuthProvider>().finishRecovery(_password.text);
    if (!mounted) return;
    if (failure == null) {
      widget.onDone();
    } else {
      setState(() {
        _busy = false;
        _problem = AppStrings.authFailureMessage(failure);
      });
    }
  }

  Widget _field(TextEditingController c, String label, String? error,
          {String? helper}) =>
      FieldShell(
        label: label,
        helperText: helper,
        errorText: error,
        child: TextField(
          controller: c,
          obscureText: !_show,
          autocorrect: false,
          enableSuggestions: false,
          autofillHints: const [AutofillHints.newPassword],
          decoration: appInputDecoration(hasError: error != null).copyWith(
            suffixIcon: IconButton(
              tooltip: _show
                  ? AppStrings.hidePassword
                  : AppStrings.showPassword,
              icon: Icon(
                _show
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
              onPressed: () => setState(() => _show = !_show),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final email = context.select<AuthProvider, String>(
      (a) => a.recovery?.email ?? '',
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.newPasswordTitle),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          children: [
            Text(AppStrings.newPasswordFor(email), style: AppTypography.body),
            if (_problem != null) ...[
              const SizedBox(height: AppSpacing.lg),
              Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: const BoxDecoration(
                  color: AppColors.dangerTint,
                  borderRadius: AppRadius.controlAll,
                ),
                child: Text(
                  _problem!,
                  style: AppTypography.body.copyWith(
                    color: AppColors.dangerText,
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xxl),
            _field(
              _password,
              AppStrings.newPasswordLabel,
              _passwordError,
              helper: AppStrings.passwordHelper,
            ),
            const SizedBox(height: AppSpacing.xl),
            _field(_again, AppStrings.confirmNewPasswordLabel, _againError),
            const SizedBox(height: AppSpacing.xxl),
            AppButton.primary(
              label: AppStrings.saveNewPassword,
              isLoading: _busy,
              onPressed: _save,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton.text(
              label: AppStrings.cancel,
              expand: true,
              onPressed: _busy
                  ? null
                  : () => context.read<AuthProvider>().cancelRecovery(),
            ),
          ],
        ),
      ),
    );
  }
}
