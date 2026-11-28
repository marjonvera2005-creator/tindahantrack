import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'device_owner_store.dart';

/// Why an account action failed, in terms a screen can explain.
enum AuthFailure {
  noInternet,
  invalidCredentials,
  emailInUse,
  weakPassword,
  invalidEmail,
  emailNotConfirmed,
  rateLimited,
  signupDisabled,

  /// The 6-digit reset code is wrong or too old.
  badCode,

  /// The new password is the same as the old one.
  samePassword,
  unknown,
}

sealed class AuthOutcome {
  const AuthOutcome();
}

class AuthSuccess extends AuthOutcome {
  const AuthSuccess(this.owner);
  final DeviceOwner owner;
}

/// Sign-up worked but Supabase wants the email confirmed before sign-in.
class AuthNeedsEmailConfirmation extends AuthOutcome {
  const AuthNeedsEmailConfirmation(this.email);
  final String email;
}

class AuthFailed extends AuthOutcome {
  const AuthFailed(this.failure);
  final AuthFailure failure;
}

/// Account actions. Every one needs internet; the rest of the app does not.
abstract interface class AuthService {
  Future<AuthOutcome> signIn(String email, String password);
  Future<AuthOutcome> createAccount(String email, String password);

  /// Clears the cloud session on this phone. Never throws.
  Future<void> signOut();

  /// Emails a reset link (and a code, if the email template shows one).
  /// Null when sent.
  Future<AuthFailure?> sendResetCode(String email);

  /// The reset link was opened on this phone: the account is signed in
  /// for a moment so a new password can be set.
  Stream<DeviceOwner> get passwordRecoveries;

  /// Checks the emailed code, sets [newPassword] and signs in.
  Future<AuthOutcome> resetWithCode(
    String email,
    String code,
    String newPassword,
  );

  /// Sets a new password for the signed-in account. Null when saved.
  Future<AuthFailure?> changePassword(String newPassword);

  /// True while a usable cloud session exists (needed only for sync).
  bool get hasCloudSession;

  /// Emits whenever [hasCloudSession] may have changed.
  Stream<bool> get cloudSessionChanges;
}

class SupabaseAuthService implements AuthService {
  SupabaseAuthService(this._auth);

  final GoTrueClient _auth;

  static const Duration _timeout = Duration(seconds: 20);

  /// Where Supabase's "Reset password" link sends the phone. Must be in
  /// Supabase → Authentication → URL Configuration → Redirect URLs.
  static const String resetRedirect = 'ph.tindahantrack://reset-password';

  @override
  Stream<DeviceOwner> get passwordRecoveries => _auth.onAuthStateChange
      .where(
        (s) =>
            s.event == AuthChangeEvent.passwordRecovery &&
            s.session != null,
      )
      .map(
        (s) => DeviceOwner(
          userId: s.session!.user.id,
          email: s.session!.user.email ?? '',
        ),
      );

  @override
  bool get hasCloudSession => _auth.currentSession != null;

  @override
  Stream<bool> get cloudSessionChanges =>
      _auth.onAuthStateChange.map((state) => state.session != null);

  @override
  Future<AuthOutcome> signIn(String email, String password) async {
    try {
      final res = await _auth
          .signInWithPassword(email: email.trim(), password: password)
          .timeout(_timeout);
      final user = res.user;
      if (user == null) return const AuthFailed(AuthFailure.unknown);
      return AuthSuccess(DeviceOwner(userId: user.id, email: user.email ?? ''));
    } catch (e) {
      return AuthFailed(mapAuthError(e));
    }
  }

  @override
  Future<AuthOutcome> createAccount(String email, String password) async {
    try {
      final res = await _auth
          .signUp(email: email.trim(), password: password)
          .timeout(_timeout);
      final user = res.user;
      if (user == null) return const AuthFailed(AuthFailure.unknown);
      // With "Confirm email" turned on, Supabase returns no session.
      if (res.session == null) return AuthNeedsEmailConfirmation(email.trim());
      return AuthSuccess(DeviceOwner(userId: user.id, email: user.email ?? ''));
    } catch (e) {
      return AuthFailed(mapAuthError(e));
    }
  }

  @override
  Future<AuthFailure?> sendResetCode(String email) async {
    try {
      await _auth
          .resetPasswordForEmail(email.trim(), redirectTo: resetRedirect)
          .timeout(_timeout);
      return null;
    } catch (e) {
      return mapAuthError(e);
    }
  }

  @override
  Future<AuthOutcome> resetWithCode(
    String email,
    String code,
    String newPassword,
  ) async {
    try {
      final res = await _auth
          .verifyOTP(
            email: email.trim(),
            token: code.trim(),
            type: OtpType.recovery,
          )
          .timeout(_timeout);
      final user = res.user;
      if (user == null) return const AuthFailed(AuthFailure.badCode);
      await _auth
          .updateUser(UserAttributes(password: newPassword))
          .timeout(_timeout);
      return AuthSuccess(DeviceOwner(userId: user.id, email: user.email ?? ''));
    } catch (e) {
      return AuthFailed(mapAuthError(e));
    }
  }

  @override
  Future<AuthFailure?> changePassword(String newPassword) async {
    try {
      await _auth
          .updateUser(UserAttributes(password: newPassword))
          .timeout(_timeout);
      return null;
    } catch (e) {
      return mapAuthError(e);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut(scope: SignOutScope.local).timeout(_timeout);
    } catch (_) {
      // Offline sign-out still clears the local session; nothing to report.
    }
  }
}

/// Maps Supabase and network errors to [AuthFailure].
AuthFailure mapAuthError(Object error) {
  if (error is AuthRetryableFetchException ||
      error is SocketException ||
      error is TimeoutException ||
      error is HandshakeException) {
    return AuthFailure.noInternet;
  }
  if (error is AuthWeakPasswordException) return AuthFailure.weakPassword;
  if (error is AuthException) {
    switch (error.code) {
      case 'invalid_credentials':
        return AuthFailure.invalidCredentials;
      case 'user_already_exists':
      case 'email_exists':
        return AuthFailure.emailInUse;
      case 'weak_password':
        return AuthFailure.weakPassword;
      case 'email_address_invalid':
      case 'validation_failed':
        return AuthFailure.invalidEmail;
      case 'email_not_confirmed':
        return AuthFailure.emailNotConfirmed;
      case 'over_request_rate_limit':
      case 'over_email_send_rate_limit':
        return AuthFailure.rateLimited;
      case 'otp_expired':
      case 'otp_disabled':
        return AuthFailure.badCode;
      case 'same_password':
        return AuthFailure.samePassword;
      case 'signup_disabled':
      case 'email_provider_disabled':
        return AuthFailure.signupDisabled;
    }
    if (error.statusCode == '429') return AuthFailure.rateLimited;
    if (error.message.toLowerCase().contains('invalid login')) {
      return AuthFailure.invalidCredentials;
    }
  }
  return AuthFailure.unknown;
}
