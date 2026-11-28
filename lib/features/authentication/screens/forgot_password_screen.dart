import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/field_shell.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/auth_service.dart';
import 'auth_screen.dart';

/// Forgot password (Phase 20): email a code, then type it with a new
/// password. Needs internet. Signs in when done.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _codePattern = RegExp(r'^\d{6,10}$');

  late final _email = TextEditingController(text: widget.initialEmail);
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _again = TextEditingController();

  bool _codeSent = false;
  bool _useCode = false;
  bool _busy = false;
  bool _show = false;
  String? _emailError;
  String? _codeError;
  String? _passwordError;
  String? _againError;
  String? _banner;
  bool _bannerIsError = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    FocusScope.of(context).unfocus();
    final email = _email.text.trim();
    setState(() {
      _emailError = _emailPattern.hasMatch(email)
          ? null
          : AppStrings.emailInvalid;
      _banner = null;
    });
    if (_emailError != null) return;
    setState(() => _busy = true);
    final failure = await context.read<AuthProvider>().sendResetCode(email);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (failure == null) {
        _codeSent = true;
        _bannerIsError = false;
        _banner = AppStrings.resetLinkSent(email);
      } else {
        _bannerIsError = true;
        _banner = AppStrings.authFailureMessage(failure);
      }
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _codeError = _codePattern.hasMatch(_code.text.trim())
          ? null
          : AppStrings.codeInvalid;
      _passwordError = passwordProblemText(_password.text);
      _againError = _again.text == _password.text
          ? null
          : AppStrings.passwordsDontMatch;
      _banner = null;
    });
    if (_codeError != null || _passwordError != null || _againError != null) {
      return;
    }
    setState(() => _busy = true);
    final outcome = await context.read<AuthProvider>().resetWithCode(
      _email.text.trim(),
      _code.text.trim(),
      _password.text,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    switch (outcome) {
      case AuthSuccess():
        // Signed in: the app opens the store.
        Navigator.of(context).popUntil((route) => route.isFirst);
      case AuthFailed(:final failure):
        setState(() {
          _bannerIsError = true;
          _banner = AppStrings.authFailureMessage(failure);
        });
      case AuthNeedsEmailConfirmation():
        setState(() {
          _bannerIsError = true;
          _banner = AppStrings.authFailureMessage(
            AuthFailure.emailNotConfirmed,
          );
        });
    }
  }

  Widget _passwordField(
    TextEditingController c,
    String label,
    String? error, {
    String? helper,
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
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.resetTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          children: [
            Text(AppStrings.resetIntro, style: AppTypography.body),
            if (_banner != null) ...[
              const SizedBox(height: AppSpacing.lg),
              Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: _bannerIsError
                      ? AppColors.dangerTint
                      : AppColors.successTint,
                  borderRadius: AppRadius.controlAll,
                ),
                child: Text(
                  _banner!,
                  style: AppTypography.body.copyWith(
                    color: _bannerIsError
                        ? AppColors.dangerText
                        : AppColors.successText,
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xxl),
            FieldShell(
              label: AppStrings.emailLabel,
              errorText: _emailError,
              child: TextField(
                controller: _email,
                enabled: !_codeSent,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                autofillHints: const [AutofillHints.email],
                decoration: appInputDecoration(
                  hasError: _emailError != null,
                  hintText: 'name@example.com',
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            if (!_codeSent)
              AppButton.primary(
                label: AppStrings.sendCode,
                isLoading: _busy,
                onPressed: _sendCode,
              )
            else if (!_useCode) ...[
              Text(AppStrings.resetLinkHow, style: AppTypography.body),
              const SizedBox(height: AppSpacing.xl),
              AppButton.secondary(
                label: AppStrings.resendCode,
                onPressed: _busy ? null : _sendCode,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton.text(
                label: AppStrings.typeCodeInstead,
                expand: true,
                onPressed: () => setState(() => _useCode = true),
              ),
            ] else ...[
              FieldShell(
                label: AppStrings.codeLabel,
                errorText: _codeError,
                child: TextField(
                  controller: _code,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  maxLength: 10,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  decoration: appInputDecoration(
                    hasError: _codeError != null,
                  ).copyWith(counterText: ''),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              _passwordField(
                _password,
                AppStrings.newPasswordLabel,
                _passwordError,
                helper: AppStrings.passwordHelper,
              ),
              const SizedBox(height: AppSpacing.xl),
              _passwordField(
                _again,
                AppStrings.confirmNewPasswordLabel,
                _againError,
              ),
              const SizedBox(height: AppSpacing.xxl),
              AppButton.primary(
                label: AppStrings.saveNewPassword,
                isLoading: _busy,
                onPressed: _save,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton.text(
                label: AppStrings.resendCode,
                expand: true,
                onPressed: _busy ? null : _sendCode,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
