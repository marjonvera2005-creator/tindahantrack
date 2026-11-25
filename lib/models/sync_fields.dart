import 'enums.dart';

/// Sync bookkeeping carried by every editable synced row.
///
/// [version] goes up by one on every local edit. The server only accepts an
/// upload whose version is higher than the one it has (docs section 10).
class SyncFields {
  const SyncFields({
    this.version = 1,
    this.status = SyncStatus.pending,
    this.error,
  });

  final int version;
  final SyncStatus status;
  final String? error;

  /// State after a local edit: newer version, waiting to upload.
  SyncFields edited() =>
      SyncFields(version: version + 1, status: SyncStatus.pending);

  Map<String, Object?> toRow() => {
        'version': version,
        'sync_status': status.code,
        'sync_error': error,
      };

  static SyncFields fromRow(Map<String, Object?> row) => SyncFields(
        version: row['version'] as int? ?? 1,
        status: SyncStatus.fromCode(row['sync_status'] as String),
        error: row['sync_error'] as String?,
      );
}
