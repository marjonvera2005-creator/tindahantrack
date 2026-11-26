import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/constants/app_strings.dart';
import 'package:tindahantrack/core/constants/app_strings_tl.dart';
import 'package:tindahantrack/core/storage/key_value_store.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/services/language_store.dart';

void main() {
  tearDown(() => AppStrings.language.value = AppLanguage.english);

  test('texts follow the chosen language', () {
    expect(AppStrings.cancel, 'Cancel');
    expect(AppStrings.itemCount(3), '3 items');
    AppStrings.language.value = AppLanguage.taglish;
    expect(AppStrings.cancel, 'Kanselahin');
    expect(AppStrings.itemCount(3), '3 item');
    expect(AppStrings.stockStateLabel(StockState.low), 'Paubos na');
    // Not translated (developer screen): English.
    expect(AppStrings.galleryTitle, 'Component gallery');
  });

  test('every Taglish text belongs to an English one', () {
    final source = File('lib/core/constants/app_strings.dart')
        .readAsStringSync();
    final names = RegExp(r'static String get (\w+)')
        .allMatches(source)
        .map((m) => m.group(1))
        .toSet();
    final unknown = taglishTexts.keys.where((k) => !names.contains(k));
    expect(unknown, isEmpty);
    expect(taglishTexts.values.where((v) => v.trim().isEmpty), isEmpty);
  });

  test('the choice is saved on the phone', () async {
    final kv = InMemoryKeyValueStore();
    await LanguageStore(kv).set(AppLanguage.taglish);
    AppStrings.language.value = AppLanguage.english;
    await LanguageStore(kv).load();
    expect(AppStrings.language.value, AppLanguage.taglish);
    expect(await kv.read(LanguageStore.key), 'tl');
  });
}
