import 'dart:isolate';

import 'package:uuid/uuid.dart';

import '../core/database/app_database.dart';
import '../core/database/db_values.dart';
import '../core/events/local_change_bus.dart';
import '../core/utils/date_utils.dart';
import '../core/utils/pin_hash.dart';
import '../core/utils/result.dart';
import '../models/staff.dart';
import 'repository_support.dart';

/// Why a staff change was refused (the `detail` of an Err).
abstract final class StaffRule {
  static const String name = 'name';

  /// Another active staff member already has this name.
  static const String nameTaken = 'name_taken';

  /// Not digits, or not the same length as the owner's PIN.
  static const String pin = 'pin';

  /// The owner or another staff member already uses this PIN.
  static const String pinTaken = 'pin_taken';

  /// Already [StaffRepository.maxStaff] staff.
  static const String tooMany = 'too_many';
}

/// Staff members and their PINs. The owner adds and removes them; staff
/// cannot change anything here.
class StaffRepository {
  StaffRepository({
    required this.database,
    required this.ownerId,
    required this.changes,
    DateTime Function()? now,
    String Function()? newId,
    this.iterations = PinHash.defaultIterations,
    this.runHashInIsolate = true,
  }) : _now = now ?? DateTime.now,
       _newId = newId ?? const Uuid().v4;

  final AppDatabase database;
  final String ownerId;
  final LocalChangeBus changes;
  final DateTime Function() _now;
  final String Function() _newId;
  final int iterations;
  final bool runHashInIsolate;

  static const int maxStaff = 10;

  /// Active staff, by name.
  Future<List<StaffMember>> list() async {
    final rows = await database.db.query(
      'staff',
      where: 'owner_id = ? AND deleted_at IS NULL',
      whereArgs: [ownerId],
      orderBy: 'name COLLATE NOCASE',
    );
    return rows.map(StaffMember.fromRow).toList();
  }

  /// Active staff with their completed sales today.
  Future<List<StaffWithToday>> listWithToday() async {
    final today = AppDates.today(_now());
    final rows = await database.db.rawQuery(
      '''
      SELECT st.*,
        (SELECT COUNT(*) FROM sales s WHERE s.staff_id = st.id
           AND s.status = 'completed'
           AND s.transaction_at >= ? AND s.transaction_at < ?) AS n,
        (SELECT COALESCE(SUM(s.total_centavos), 0) FROM sales s
           WHERE s.staff_id = st.id AND s.status = 'completed'
           AND s.transaction_at >= ? AND s.transaction_at < ?) AS total
      FROM staff st
      WHERE st.owner_id = ? AND st.deleted_at IS NULL
      ORDER BY st.name COLLATE NOCASE
      ''',
      [
        DbValues.ms(today.start),
        DbValues.ms(today.end),
        DbValues.ms(today.start),
        DbValues.ms(today.end),
        ownerId,
      ],
    );
    return [
      for (final r in rows)
        StaffWithToday(
          StaffMember.fromRow(r),
          r['n']! as int,
          r['total']! as int,
        ),
    ];
  }

  /// Any staff member, removed ones too (old sales show their name).
  Future<StaffMember?> find(String id) async {
    final rows = await database.db.query(
      'staff',
      where: 'id = ?',
      whereArgs: [id],
    );
    return rows.isEmpty ? null : StaffMember.fromRow(rows.first);
  }

  /// Adds a staff member. [pinLength] is the owner's PIN length, so one PIN
  /// pad fits everybody. [isOwnerPin] stops the owner's own PIN being used.
  Future<Result<StaffMember>> add({
    required String name,
    required String pin,
    required int pinLength,
    required Future<bool> Function(String pin) isOwnerPin,
  }) => guardDb(() async {
    final clean = cleanName(name);
    if (clean.isEmpty || clean.length > 40) {
      return const Err(AppFailure.invalidInput, StaffRule.name);
    }
    if (pin.length != pinLength || !RegExp(r'^\d+$').hasMatch(pin)) {
      return const Err(AppFailure.invalidInput, StaffRule.pin);
    }
    final current = await list();
    if (current.length >= maxStaff) {
      return const Err(AppFailure.invalidInput, StaffRule.tooMany);
    }
    if (current.any((s) => s.name.toLowerCase() == clean.toLowerCase())) {
      return const Err(AppFailure.duplicateName, StaffRule.nameTaken);
    }
    if (await isOwnerPin(pin) || await _matchIn(pin, current) != null) {
      return const Err(AppFailure.invalidInput, StaffRule.pinTaken);
    }
    final hash = runHashInIsolate
        ? await _hashInBackground(pin, iterations)
        : PinHash.create(pin, iterations: iterations);
    final now = _now();
    final member = StaffMember(
      id: _newId(),
      ownerId: ownerId,
      name: clean,
      pinHash: hash,
      createdAt: now,
      updatedAt: now,
    );
    await database.db.insert('staff', member.toRow());
    changes.emit({AppTable.staff});
    return Ok(member);
  });

  /// Removes a staff member: their PIN stops working at once. Their past
  /// sales keep their name.
  Future<Result<void>> remove(String id) => guardDb(() async {
    final member = await find(id);
    if (member == null || !member.isActive) {
      return const Err(AppFailure.notFound);
    }
    await database.db.update(
      'staff',
      member.removed(_now()).toRow(),
      where: 'id = ?',
      whereArgs: [id],
    );
    changes.emit({AppTable.staff});
    return const Ok(null);
  });

  /// The active staff member whose PIN this is, or null.
  Future<StaffMember?> matchPin(String pin) async =>
      _matchIn(pin, await list());

  Future<StaffMember?> _matchIn(String pin, List<StaffMember> staff) async {
    if (staff.isEmpty) return null;
    final hashes = [for (final s in staff) s.pinHash];
    final i = runHashInIsolate
        ? await _matchInBackground(pin, hashes)
        : _firstMatch(pin, hashes);
    return i < 0 ? null : staff[i];
  }
}

// Top-level on purpose: a closure made inside a method can carry the
// repository (database, streams) with it, and that can't be sent to
// another isolate. These only carry the PIN and the hashes.
Future<String> _hashInBackground(String pin, int iterations) =>
    Isolate.run(() => PinHash.create(pin, iterations: iterations));

Future<int> _matchInBackground(String pin, List<String> hashes) =>
    Isolate.run(() => _firstMatch(pin, hashes));

int _firstMatch(String pin, List<String> hashes) {
  for (var i = 0; i < hashes.length; i++) {
    if (PinHash.verify(pin, hashes[i])) return i;
  }
  return -1;
}
