import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/utils/password_rule.dart';
import '../../../core/widgets/field_shell.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/auth_service.dart';
import 'forgot_password_screen.dart';

enum AuthMode { createAccount, signIn }

/// Create account or sign in (S02). Needs internet; shows a clear banner
/// when there is none.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.mode});

  final AuthMode mode;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  late AuthMode _mode = widget.mode;
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _showPassword = false;
  bool _submitting = false;
  bool _attempted = false;
  String? _bannerText;
  bool _bannerIsError = true;

  bool get _isCreate => _mode == AuthMode.createAccount;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String? get _emailError {
    if (!_attempted) return null;
    return _emailPattern.hasMatch(_email.text.trim())
        ? null
        : AppStrings.emailInvalid;
  }

  String? get _passwordError {
    if (!_attempted) return null;
    if (_password.text.isEmpty) return AppStrings.passwordRequired;
    // New passwords follow the rule; an older password still signs in.
    if (_isCreate) return passwordProblemText(_password.text);
    return null;
  }

  String? get _confirmError {
    if (!_attempted || !_isCreate) return null;
    return _confirm.text == _password.text
        ? null
        : AppStrings.passwordsDontMatch;
  }

  void _switchMode() {
    setState(() {
      _mode = _isCreate ? AuthMode.signIn : AuthMode.createAccount;
      _attempted = false;
      _bannerText = null;
      _confirm.clear();
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _attempted = true;
      _bannerText = null;
    });
    if (_emailError != null ||
        _passwordError != null ||
        _confirmError != null) {
      return;
    }

    setState(() => _submitting = true);
    final auth = context.read<AuthProvider>();
    final email = _email.text.trim();
    final outcome = _isCreate
        ? await auth.createAccount(email, _password.text)
        : await auth.signIn(email, _password.text);
    if (!mounted) return;
    setState(() => _submitting = false);

    switch (outcome) {
      case AuthSuccess():
        // The root screen switches to the signed-in flow.
        Navigator.of(context).popUntil((route) => route.isFirst);
      case AuthNeedsEmailConfirmation(:final email):
        setState(() {
          _mode = AuthMode.signIn;
          _attempted = false;
          _password.clear();
          _confirm.clear();
          _bannerIsError = false;
          _bannerText = AppStrings.confirmEmailSent(email);
        });
      case AuthFailed(:final failure):
        setState(() {
          _bannerIsError = true;
          _bannerText = AppStrings.authFailureMessage(failure);
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _isCreate
        ? AppStrings.createAccountTitle
        : AppStrings.signInTitle;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          children: [
            Text(
              _isCreate
                  ? AppStrings.createAccountIntro
                  : AppStrings.signInIntro,
              style: AppTypography.body,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(AppStrings.oneTimeInternet, style: AppTypography.caption),
            if (_bannerText != null) ...[
              const SizedBox(height: AppSpacing.lg),
              _Banner(text: _bannerText!, isError: _bannerIsError),
            ],
            const SizedBox(height: AppSpacing.xxl),
            FieldShell(
              label: AppStrings.emailLabel,
              errorText: _emailError,
              child: TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                autofillHints: const [AutofillHints.email],
                decoration: appInputDecoration(
                  hasError: _emailError != null,
                  hintText: 'name@example.com',
                ),
                onChanged: (_) => _attempted ? setState(() {}) : null,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            FieldShell(
              label: AppStrings.passwordLabel,
              helperText: _isCreate ? AppStrings.passwordHelper : null,
              errorText: _passwordError,
              child: TextField(
                controller: _password,
                obscureText: !_showPassword,
                textInputAction: _isCreate
                    ? TextInputAction.next
                    : TextInputAction.done,
                autocorrect: false,
                enableSuggestions: false,
                autofillHints: [
                  _isCreate
                      ? AutofillHints.newPassword
                      : AutofillHints.password,
                ],
                decoration: appInputDecoration(hasError: _passwordError != null)
                    .copyWith(
                      suffixIcon: IconButton(
                        tooltip: _showPassword
                            ? AppStrings.hidePassword
                            : AppStrings.showPassword,
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                        onPressed: () =>
                            setState(() => _showPassword = !_showPassword),
                      ),
                    ),
                onChanged: (_) => _attempted ? setState(() {}) : null,
                onSubmitted: (_) => _isCreate ? null : _submit(),
              ),
            ),
            if (!_isCreate) ...[
              const SizedBox(height: AppSpacing.xs),
              Align(
                alignment: Alignment.centerRight,
                child: AppButton.text(
                  label: AppStrings.forgotPassword,
                  onPressed: _submitting
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ForgotPasswordScreen(
                              initialEmail: _email.text.trim(),
                            ),
                          ),
                        ),
                ),
              ),
              Text(AppStrings.signInStaffHint, style: AppTypography.caption),
            ],
            if (_isCreate) ...[
              const SizedBox(height: AppSpacing.xl),
              FieldShell(
                label: AppStrings.confirmPasswordLabel,
                errorText: _confirmError,
                child: TextField(
                  controller: _confirm,
                  obscureText: !_showPassword,
                  textInputAction: TextInputAction.done,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: appInputDecoration(
                    hasError: _confirmError != null,
                  ),
                  onChanged: (_) => _attempted ? setState(() {}) : null,
                  onSubmitted: (_) => _submit(),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xxxl),
            AppButton.primary(
              label: _isCreate
                  ? AppStrings.createAccountButton
                  : AppStrings.signInButton,
              isLoading: _submitting,
              onPressed: _submit,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton.text(
              label: _isCreate
                  ? AppStrings.switchToSignIn
                  : AppStrings.switchToCreate,
              expand: true,
              onPressed: _submitting ? null : _switchMode,
            ),
          ],
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text, required this.isError});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final fg = isError ? AppColors.dangerText : AppColors.successText;
    final bg = isError ? AppColors.dangerTint : AppColors.successTint;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: AppRadius.controlAll,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isError ? AppIcons.warningCircle : AppIcons.checkCircle,
              color: fg,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(text, style: AppTypography.body.copyWith(color: fg)),
            ),
          ],
        ),
      ),
    );
  }
}

/// The message for a new password that breaks [PasswordRule], or null.
String? passwordProblemText(String password) =>
    switch (PasswordRule.check(password)) {
      PasswordProblem.empty => AppStrings.passwordRequired,
      PasswordProblem.tooShort => AppStrings.passwordTooShort,
      PasswordProblem.noSymbol => AppStrings.passwordNeedsSymbol,
      null => null,
    };
