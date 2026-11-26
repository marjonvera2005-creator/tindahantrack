import '../core/constants/app_strings.dart';
import '../core/storage/key_value_store.dart';

/// Remembers the app language on this phone (Settings > Language).
class LanguageStore {
  const LanguageStore(this._store);

  final KeyValueStore _store;
  static const String key = 'app_language';

  /// Applies the saved language. English when nothing is saved.
  Future<void> load() async {
    try {
      AppStrings.language.value = AppLanguage.fromCode(await _store.read(key));
    } catch (_) {
      AppStrings.language.value = AppLanguage.english;
    }
  }

  Future<void> set(AppLanguage language) async {
    AppStrings.language.value = language;
    await _store.write(key, language.code);
  }
}
