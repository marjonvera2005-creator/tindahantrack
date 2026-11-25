import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tindahantrack/services/auth_service.dart';

void main() {
  test('network problems map to noInternet', () {
    expect(mapAuthError(const SocketException('no route')),
        AuthFailure.noInternet);
    expect(mapAuthError(TimeoutException('slow')), AuthFailure.noInternet);
    expect(mapAuthError(AuthRetryableFetchException()), AuthFailure.noInternet);
  });

  test('Supabase error codes map to clear failures', () {
    AuthFailure map(String code) =>
        mapAuthError(AuthApiException('x', statusCode: '400', code: code));

    expect(map('invalid_credentials'), AuthFailure.invalidCredentials);
    expect(map('user_already_exists'), AuthFailure.emailInUse);
    expect(map('email_exists'), AuthFailure.emailInUse);
    expect(map('weak_password'), AuthFailure.weakPassword);
    expect(map('email_address_invalid'), AuthFailure.invalidEmail);
    expect(map('email_not_confirmed'), AuthFailure.emailNotConfirmed);
    expect(map('over_request_rate_limit'), AuthFailure.rateLimited);
    expect(map('signup_disabled'), AuthFailure.signupDisabled);
    expect(map('something_new'), AuthFailure.unknown);
  });

  test('older error responses without codes still map', () {
    expect(
      mapAuthError(const AuthException('Invalid login credentials')),
      AuthFailure.invalidCredentials,
    );
    expect(
      mapAuthError(const AuthException('slow down', statusCode: '429')),
      AuthFailure.rateLimited,
    );
    expect(mapAuthError(StateError('?')), AuthFailure.unknown);
  });
}
