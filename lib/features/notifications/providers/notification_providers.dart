import '../../../core/database/app_database.dart';
import '../../../models/app_notification.dart';
import '../../../providers/reloading_provider.dart';
import '../../../session/owner_session.dart';

/// The stock alert list. Reloads when alerts are added or read.
class NotificationListProvider
    extends ReloadingProvider<List<AppNotification>> {
  NotificationListProvider(this._session)
    : super(_session.changes, {AppTable.notifications}) {
    reload();
  }

  final OwnerSession _session;

  @override
  Future<List<AppNotification>> fetch() => _session.notifications.list();
}

/// Unread count for the bell on Home.
class UnreadAlertsProvider extends ReloadingProvider<int> {
  UnreadAlertsProvider(this._session)
    : super(_session.changes, {AppTable.notifications}) {
    reload();
  }

  final OwnerSession _session;

  @override
  Future<int> fetch() => _session.notifications.unreadCount();
}
