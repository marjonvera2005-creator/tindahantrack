import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../core/database/app_database.dart';

/// Why a picked file can't be restored.
enum BackupProblem { notBackup, tooNew, wrongAccount }

/// Backup files (docs section 10.8): a full copy of the owner's database
/// that can be shared and restored. Product photos and the PIN are not in
/// it.
///
/// Android 6 has SQLite 3.8, which lacks `VACUUM INTO`, so the file is
/// copied while the database is locked, then turned into one file.
class BackupService {
  BackupService({
    this.factory,
    Future<Directory> Function()? backupsDir,
    Future<Directory> Function()? tempDir,
    DateTime Function()? now,
  }) : _backupsDir = backupsDir ?? _defaultBackupsDir,
       _tempDir = tempDir ?? getTemporaryDirectory,
       _now = now ?? DateTime.now;

  /// Tests pass the desktop SQLite factory.
  final DatabaseFactory? factory;
  final Future<Directory> Function() _backupsDir;
  final Future<Directory> Function() _tempDir;
  final DateTime Function() _now;

  DatabaseFactory get _db => factory ?? databaseFactory;

  static Future<Directory> _defaultBackupsDir() async => Directory(
    p.join((await getApplicationDocumentsDirectory()).path, 'backups'),
  );

  static const _required = {'profiles', 'settings', 'products', 'sales'};

  /// Writes `tindahantrack-<label>-YYYYMMDD-HHmm.db` and returns it.
  Future<File> create(AppDatabase database, {String label = 'backup'}) async {
    final dir = await _backupsDir();
    await dir.create(recursive: true);
    final t = _now();
    String two(int n) => n.toString().padLeft(2, '0');
    final stamp =
        '${t.year}${two(t.month)}${two(t.day)}-${two(t.hour)}${two(t.minute)}';
    final target = File(p.join(dir.path, 'tindahantrack-$label-$stamp.db'));
    final work = p.join(dir.path, '.work-${t.microsecondsSinceEpoch}.db');

    // Inside a transaction nothing else in the app can write, so the
    // database file and its write-ahead log are copied as one moment.
    await database.transaction((_) async {
      await File(database.path).copy(work);
      final wal = File('${database.path}-wal');
      if (await wal.exists()) await wal.copy('$work-wal');
    });

    // Opening the copy folds the log in; DELETE mode leaves one file.
    final copy = await _db.openDatabase(
      work,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    try {
      await copy.rawQuery('PRAGMA journal_mode = DELETE');
    } finally {
      await copy.close();
    }
    for (final extra in ['-wal', '-shm', '-journal']) {
      final f = File('$work$extra');
      if (await f.exists()) await f.delete();
    }
    if (await target.exists()) await target.delete();
    return File(work).rename(target.path);
  }

  /// Saves a picked file (it may come from Google Drive) to a temporary
  /// file this app can open.
  Future<String> copyPicked(Stream<List<int>> bytes) async {
    final dir = await _tempDir();
    final path = p.join(
      dir.path,
      'picked-${_now().microsecondsSinceEpoch}.db',
    );
    final sink = File(path).openWrite();
    await sink.addStream(bytes);
    await sink.close();
    return path;
  }

  /// Null when [path] is a TindahanTrack backup of [ownerId] this version
  /// can open.
  Future<BackupProblem?> check(String path, String ownerId) async {
    Database? db;
    try {
      db = await _db.openDatabase(
        path,
        options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
      );
      final version = await db.getVersion();
      if (version < 1) return BackupProblem.notBackup;
      if (version > AppDatabase.schemaVersion) return BackupProblem.tooNew;
      final tables = {
        for (final r in await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table'",
        ))
          r['name']! as String,
      };
      if (!tables.containsAll(_required)) return BackupProblem.notBackup;
      final owners = {
        for (final r in await db.rawQuery('SELECT id FROM profiles'))
          r['id']! as String,
        for (final r in await db.rawQuery('SELECT owner_id FROM settings'))
          r['owner_id']! as String,
      };
      if (owners.isEmpty) return BackupProblem.notBackup;
      if (owners.length != 1 || owners.single != ownerId) {
        return BackupProblem.wrongAccount;
      }
      return null;
    } catch (_) {
      return BackupProblem.notBackup;
    } finally {
      await db?.close();
    }
  }

  /// Puts [backupPath] where the owner's database lives. The database
  /// must be closed.
  static Future<void> replaceDatabaseFile(
    String backupPath,
    String databasePath,
  ) async {
    for (final extra in ['', '-wal', '-shm', '-journal']) {
      final f = File('$databasePath$extra');
      if (await f.exists()) await f.delete();
    }
    await File(backupPath).copy(databasePath);
  }
}
