import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/database/app_database.dart';
import 'package:tindahantrack/core/utils/result.dart';
import 'package:tindahantrack/models/enums.dart';
import 'package:tindahantrack/repositories/settings_repository.dart';
import 'package:tindahantrack/session/owner_session.dart';

import '../helpers/db.dart';

void main() {
  late OwnerSession session;
  var clock = DateTime.utc(2026, 11, 25, 8);

  setUp(() async {
    clock = DateTime.utc(2026, 11, 25, 8);
    session = await openTestSession(now: () => clock);
  });

  tearDown(() => session.close());

  test('a new phone has no store yet', () async {
    expect(await session.settings.load(), isNull);
  });

  test('createStore saves a cleaned name, pending upload', () async {
    final changed = <Set<AppTable>>[];
    final sub = session.changes.changes.listen(changed.add);

    final result =
        await session.settings.createStore('  Tindahan   ni Aling Nena ');
    final settings = (result as Ok).value;
    expect(settings.storeName, 'Tindahan ni Aling Nena');
    expect(settings.sync.version, 1);
    expect(settings.sync.status, SyncStatus.pending);
    expect(settings.notifyLowStock, isTrue);

    final loaded = await session.settings.load();
    expect(loaded?.storeName, 'Tindahan ni Aling Nena');

    await Future<void>.delayed(Duration.zero);
    expect(changed, [
      {AppTable.settings},
    ]);
    await sub.cancel();
  });

  test('empty or too-long names are refused', () async {
    expect(
      (await session.settings.createStore('   ') as Err).failure,
      AppFailure.invalidInput,
    );
    expect(
      (await session.settings.createStore('x' * 61) as Err).failure,
      AppFailure.invalidInput,
    );
    // Numbers only is almost always a typo.
    expect(
      (await session.settings.createStore('10') as Err).failure,
      AppFailure.invalidInput,
    );
    expect(await session.settings.load(), isNull);
  });

  test('rename bumps the version and marks it for upload', () async {
    await session.settings.createStore('Tindahan ni Aling Nena');
    clock = clock.add(const Duration(minutes: 5));
    final renamed =
        (await session.settings.renameStore('Nena Store') as Ok).value;
    expect(renamed.storeName, 'Nena Store');
    expect(renamed.sync.version, 2);
    expect(renamed.sync.status, SyncStatus.pending);
    expect(renamed.updatedAt, clock);
  });

  test('names with letters and numbers are fine', () async {
    expect(SettingsRepository.isValidStoreName('Tindahan 2'), isTrue);
    expect(SettingsRepository.isValidStoreName('7-Eleven'), isTrue);
    expect(SettingsRepository.isValidStoreName("Aling Nena's Store"), isTrue);
    expect(SettingsRepository.isValidStoreName('Tindahan ni Ñora'), isTrue);
    expect(SettingsRepository.isValidStoreName('10'), isFalse);
    expect(SettingsRepository.isValidStoreName('2026-11'), isFalse);
  });

  test('rename to a number-only name is refused', () async {
    await session.settings.createStore('Tindahan ni Aling Nena');
    expect((await session.settings.renameStore('10') as Err).failure,
        AppFailure.invalidInput);
  });

  test('rename before setup reports notFound', () async {
    final result = await session.settings.renameStore('Nena Store');
    expect((result as Err).failure, AppFailure.notFound);
  });

  test('data stays after closing and reopening (survives app restart)',
      () async {
    await session.settings.createStore('Tindahan ni Aling Nena');
    final path = session.database.path;
    await session.close();
    session = await openTestSession(path: path);
    expect((await session.settings.load())?.storeName, 'Tindahan ni Aling Nena');
  });

  test('a different account on the same phone uses a separate file', () {
    expect(
      AppDatabase.fileNameFor('owner-a'),
      isNot(AppDatabase.fileNameFor('owner-b')),
    );
  });
}
