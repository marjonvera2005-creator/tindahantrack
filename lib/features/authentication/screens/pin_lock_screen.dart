import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/field_shell.dart';
import '../../../providers/app_lock_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/session_provider.dart';
import '../../../services/auth_service.dart';
import '../../../services/pin_service.dart';
import '../widgets/pin_pad.dart';

/// Covers the whole app until the right PIN is entered (S06).
class PinLockScreen extends StatefulWidget {
  const PinLockScreen({super.key});

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  String? _message;
  bool _checking = false;
  int _waitSeconds = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _checkExistingWait();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _checkExistingWait() async {
    final left = await context
        .read<AppLockProvider>()
        .pinService
        .lockoutRemaining();
    if (left != null && mounted) _startWait(left);
  }

  void _startWait(Duration duration) {
    _timer?.cancel();
    setState(() {
      _waitSeconds = duration.inSeconds.clamp(1, 3600);
      _message = AppStrings.pinWait(_waitSeconds);
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() {
        _waitSeconds--;
        if (_waitSeconds <= 0) {
          t.cancel();
          _message = null;
        } else {
          _message = AppStrings.pinWait(_waitSeconds);
        }
      });
    });
  }

  Future<void> _onPin(String pin) async {
    setState(() => _checking = true);
    final lock = context.read<AppLockProvider>();
    final session = context.read<SessionProvider>();
    // Staff PINs live in the store's data: right after the app starts it
    // may still be opening, so wait a moment for it.
    for (var i = 0;
        i < 50 &&
            !session.hasSession &&
            (session.state == SessionState.idle ||
                session.state == SessionState.opening);
        i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    final result = await lock.tryUnlock(
      pin,
      matchStaff: session.hasSession ? session.session.staff.matchPin : null,
    );
    if (!mounted) return;
    setState(() => _checking = false);
    switch (result) {
      case PinCorrect() || PinOtherAccepted():
        break;
      case PinWrong(:final triesLeftBeforeWait):
        setState(() => _message = AppStrings.wrongPin(triesLeftBeforeWait));
      case PinLockedOut(:final remaining):
        _startWait(remaining);
    }
  }

  Future<void> _forgotPin() async {
    final removed = await showDialog<bool>(
      context: context,
      builder: (_) => const _ForgotPinDialog(),
    );
    if (removed == true && mounted) {
      await context.read<AppLockProvider>().removePin();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.pinRemovedAfterReset)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final length = context.select<AppLockProvider, int>((l) => l.pinLength);
    final waiting = _waitSeconds > 0;

    return PopScope(
      canPop: false,
      // Dark status bar icons on the light background.
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: Scaffold(
          backgroundColor: AppColors.bgApp,
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.xxl),
                child: Column(
                  children: [
                    const AppLogo(size: 112),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      AppStrings.enterPin,
                      style: AppTypography.heading,
                    ),
                    SizedBox(
                      height: 56,
                      child: Center(
                        child: _message == null
                            ? null
                            : Text(
                                _message!,
                                textAlign: TextAlign.center,
                                style: AppTypography.label.copyWith(
                                  color: AppColors.dangerText,
                                ),
                              ),
                      ),
                    ),
                    PinPad(
                      length: length,
                      enabled: !_checking && !waiting,
                      onCompleted: _onPin,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppButton.text(
                      label: AppStrings.forgotPin,
                      onPressed: _forgotPin,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Asks for the account password (online) and returns true when it is right.
class _ForgotPinDialog extends StatefulWidget {
  const _ForgotPinDialog();

  @override
  State<_ForgotPinDialog> createState() => _ForgotPinDialogState();
}

class _ForgotPinDialogState extends State<_ForgotPinDialog> {
  final _password = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_password.text.isEmpty) {
      setState(() => _error = AppStrings.passwordRequired);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final outcome = await context.read<AuthProvider>().confirmPassword(
      _password.text,
    );
    if (!mounted) return;
    switch (outcome) {
      case AuthSuccess():
        Navigator.of(context).pop(true);
      case AuthFailed(:final failure):
        setState(() {
          _busy = false;
          _error = AppStrings.authFailureMessage(failure);
        });
      case AuthNeedsEmailConfirmation():
        setState(() {
          _busy = false;
          _error = AppStrings.authFailureMessage(AuthFailure.emailNotConfirmed);
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = context.read<AuthProvider>().owner?.email ?? '';
    return AlertDialog(
      title: Text(AppStrings.forgotPinTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppStrings.forgotPinMessage),
            const SizedBox(height: AppSpacing.sm),
            Text(email, style: AppTypography.caption),
            const SizedBox(height: AppSpacing.lg),
            FieldShell(
              label: AppStrings.passwordLabel,
              errorText: _error,
              child: TextField(
                controller: _password,
                obscureText: true,
                autofocus: true,
                enableSuggestions: false,
                autocorrect: false,
                decoration: appInputDecoration(hasError: _error != null),
                onSubmitted: (_) => _submit(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        AppButton.text(
          label: AppStrings.cancel,
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
        ),
        AppButton.primary(
          label: AppStrings.removePinButton,
          expand: false,
          large: false,
          isLoading: _busy,
          onPressed: _submit,
        ),
      ],
    );
  }
}
