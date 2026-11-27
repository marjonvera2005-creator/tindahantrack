import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:tindahantrack/services/device_owner_store.dart';
import 'package:tindahantrack/services/local_notification_service.dart';
import 'package:tindahantrack/session/owner_session.dart';

/// Real SQLite (desktop build) running in the test process.
DatabaseFactory testDbFactory() {
  sqfliteFfiInit();
  return databaseFactoryFfiNoIsolate;
}

const testOwner = DeviceOwner(
  userId: '11111111-1111-4111-8111-111111111111',
  email: 'mila.santos@example.com',
);

/// A fresh database file in a temporary folder, deleted after the test run.
String tempDbPath() {
  final dir = Directory.systemTemp.createTempSync('tindahantrack_test_');
  return p.join(dir.path, 'store.db');
}

Future<OwnerSession> openTestSession({
  DeviceOwner owner = testOwner,
  String? path,
  DateTime Function()? now,
  LocalNotificationService? notifier,
}) =>
    OwnerSession.open(
      owner,
      factory: testDbFactory(),
      path: path ?? tempDbPath(),
      now: now,
      notifier: notifier,
      pinIterations: 10,
      hashPinsInIsolate: false,
    );
