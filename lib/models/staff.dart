import '../core/database/db_values.dart';
import 'sync_fields.dart';

/// A helper (tindera) who opens the app with their own PIN and can only
/// sell, scan, check stock and handle utang. Synced, so the PIN works on the
/// store's other phone too. Removed staff keep their row ([deletedAt])
/// because their sales point to it.
class StaffMember {
  const StaffMember({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.pinHash,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.sync = const SyncFields(),
  });

  final String id;
  final String ownerId;
  final String name;

  /// Salted slow hash of the PIN (never the PIN itself).
  final String pinHash;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final SyncFields sync;

  bool get isActive => deletedAt == null;

  StaffMember removed(DateTime at) => StaffMember(
    id: id,
    ownerId: ownerId,
    name: name,
    pinHash: pinHash,
    createdAt: createdAt,
    updatedAt: at,
    deletedAt: at,
    sync: sync.edited(),
  );

  Map<String, Object?> toRow() => {
    'id': id,
    'owner_id': ownerId,
    'name': name,
    'pin_hash': pinHash,
    'created_at': DbValues.ms(createdAt),
    'updated_at': DbValues.ms(updatedAt),
    'deleted_at': DbValues.msOrNull(deletedAt),
    ...sync.toRow(),
  };

  static StaffMember fromRow(Map<String, Object?> row) => StaffMember(
    id: row['id']! as String,
    ownerId: row['owner_id']! as String,
    name: row['name']! as String,
    pinHash: row['pin_hash']! as String,
    createdAt: DbValues.date(row['created_at']),
    updatedAt: DbValues.date(row['updated_at']),
    deletedAt: DbValues.dateOrNull(row['deleted_at']),
    sync: SyncFields.fromRow(row),
  );
}

/// A staff member with what they sold today (for the owner's Staff screen).
class StaffWithToday {
  const StaffWithToday(this.staff, this.salesToday, this.totalTodayCentavos);

  final StaffMember staff;
  final int salesToday;
  final int totalTodayCentavos;
}
