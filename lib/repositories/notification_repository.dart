import '../core/database/app_database.dart';
import '../core/database/daos/meta_dao.dart';
import '../core/database/daos/notification_dao.dart';
import '../core/events/local_change_bus.dart';
import '../core/utils/result.dart';
import '../models/app_notification.dart';
import 'repository_support.dart';

/// The in-app stock alert history: list, unread count, mark as read.
/// Alerts themselves are created by StockAlertService.
class NotificationRepository {
  NotificationRepository({
    required this.database,
    required this.ownerId,
    required this.changes,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final AppDatabase database;
  final String ownerId;
  final LocalChangeBus changes;
  final DateTime Function() _now;

  static const _dao = NotificationDao();
  static const _meta = MetaDao();
  static const String _promptKey = 'notification_prompt_done';

  /// Alerts that still need attention (see [NotificationDao.open]).
  Future<List<AppNotification>> list({int limit = 100}) =>
      _dao.open(database.db, ownerId, limit: limit);

  Future<int> unreadCount() => _dao.unreadCount(database.db, ownerId);

  /// Marks one alert read and returns it (null if it is not on this phone,
  /// for example a tap on an old pop-up from another account).
  Future<Result<AppNotification?>> markRead(String id) => guardDb(() async {
        final n = await _dao.findById(database.db, id);
        if (n == null || n.ownerId != ownerId) return const Ok(null);
        if (await _dao.markRead(database.db, id, _now()) > 0) {
          changes.emit({AppTable.notifications});
        }
        return Ok(await _dao.findById(database.db, id));
      });

  /// Returns how many alerts were changed.
  Future<Result<int>> markAllRead() => guardDb(() async {
        final n = await _dao.markAllRead(database.db, ownerId, _now());
        if (n > 0) changes.emit({AppTable.notifications});
        return Ok(n);
      });

  /// Whether the "Allow notifications?" step was already shown for this
  /// owner on this phone.
  Future<bool> permissionPromptDone() async =>
      await _meta.get(database.db, _promptKey) != null;

  Future<void> markPermissionPromptDone() =>
      _meta.set(database.db, _promptKey, '1');
}
