import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/supabase/supabase_config.dart';

String fakeJwt(String role) {
  String part(Map<String, Object> m) =>
      base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  return '${part({'alg': 'HS256'})}.${part({'role': role})}.signature';
}

void main() {
  const url = 'https://abcdefghijkl.supabase.co';

  test('publishable and legacy anon keys are accepted', () {
    expect(
      SupabaseConfig.validate(
        urlValue: url,
        keyValue: 'sb_publishable_abc123',
      ),
      isNull,
    );
    expect(
      SupabaseConfig.validate(urlValue: url, keyValue: fakeJwt('anon')),
      isNull,
    );
  });

  test('secret and service-role keys are refused', () {
    expect(SupabaseConfig.isSecretKey('sb_secret_abc123'), isTrue);
    expect(SupabaseConfig.isSecretKey(fakeJwt('service_role')), isTrue);
    expect(
      SupabaseConfig.validate(urlValue: url, keyValue: 'sb_secret_abc123'),
      contains('secret'),
    );
  });

  test('missing or malformed settings are reported', () {
    expect(SupabaseConfig.validate(urlValue: '', keyValue: ''), isNotNull);
    expect(
      SupabaseConfig.validate(
        urlValue: 'http://abc.supabase.co',
        keyValue: 'sb_publishable_x',
      ),
      contains('https'),
    );
  });
}
