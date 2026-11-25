import 'dart:convert';

/// Supabase connection settings, passed in at build time:
///
///   flutter run --dart-define-from-file=config/supabase.json
///
/// config/supabase.json is git-ignored. Only the publishable (anon) key may be
/// used in the app. The service-role / secret key bypasses all security rules
/// and must never be shipped; [validate] refuses to start with one.
abstract final class SupabaseConfig {
  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String publishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static bool get isConfigured => url.isNotEmpty && publishableKey.isNotEmpty;

  /// Returns a problem description, or null when the settings are usable.
  static String? validate({String? urlValue, String? keyValue}) {
    final u = urlValue ?? url;
    final k = keyValue ?? publishableKey;
    if (u.isEmpty || k.isEmpty) {
      return 'Supabase URL or key is missing.';
    }
    final parsed = Uri.tryParse(u);
    if (parsed == null || parsed.scheme != 'https' || parsed.host.isEmpty) {
      return 'SUPABASE_URL must look like https://your-project.supabase.co';
    }
    if (isSecretKey(k)) {
      return 'This is a secret (service-role) key. Use the publishable key.';
    }
    return null;
  }

  /// True for keys that must never be inside the app.
  static bool isSecretKey(String key) {
    if (key.startsWith('sb_secret_')) return true;
    // Legacy keys are JWTs; their payload says which role they grant.
    final parts = key.split('.');
    if (parts.length == 3) {
      try {
        final payload = utf8.decode(
          base64Url.decode(base64Url.normalize(parts[1])),
        );
        final role = (jsonDecode(payload) as Map<String, dynamic>)['role'];
        return role == 'service_role';
      } on FormatException {
        return false;
      }
    }
    return false;
  }
}
