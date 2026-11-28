import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/field_shell.dart';
import '../../../providers/auth_provider.dart';
import '../../authentication/screens/auth_screen.dart';

/// Settings → Change password (Phase 20). Needs internet. Asks for the
/// current password first.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _password = TextEditingController();
  final _again = TextEditingController();

  bool _busy = false;
  bool _show = false;
  String? _currentError;
  String? _passwordError;
  String? _againError;
  String? _problem;

  @override
  void dispose() {
    _current.dispose();
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _currentError =
          _current.text.isEmpty ? AppStrings.passwordRequired : null;
      _passwordError = passwordProblemText(_password.text);
      _againError = _again.text == _password.text
          ? null
          : AppStrings.passwordsDontMatch;
      _problem = null;
    });
    if (_currentError != null ||
        _passwordError != null ||
        _againError != null) {
      return;
    }
    setState(() => _busy = true);
    final failure = await context.read<AuthProvider>().changePassword(
      _current.text,
      _password.text,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (failure == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.passwordChanged)),
      );
      Navigator.of(context).pop();
    } else {
      setState(() => _problem = AppStrings.authFailureMessage(failure));
    }
  }

  Widget _field(
    TextEditingController c,
    String label,
    String? error, {
    String? helper,
    bool current = false,
  }) =>
      FieldShell(
        label: label,
        helperText: helper,
        errorText: error,
        child: TextField(
          controller: c,
          obscureText: !_show,
          autocorrect: false,
          enableSuggestions: false,
          autofillHints: [
            current ? AutofillHints.password : AutofillHints.newPassword,
          ],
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
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.changePasswordTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          children: [
            Text(AppStrings.changePasswordSubtitle, style: AppTypography.caption),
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
              _current,
              AppStrings.currentPasswordLabel,
              _currentError,
              current: true,
            ),
            const SizedBox(height: AppSpacing.xl),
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
          ],
        ),
      ),
    );
  }
}
