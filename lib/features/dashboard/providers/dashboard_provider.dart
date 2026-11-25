import '../../../core/database/app_database.dart';
import '../../../models/product_query.dart';
import '../../../providers/reloading_provider.dart';
import '../../../session/owner_session.dart';

/// Home tab numbers. Reloads whenever products, sales or stock change, so a
/// sale recorded on another tab shows here right away.
class DashboardProvider extends ReloadingProvider<DashboardSummary> {
  DashboardProvider(this._session)
    : super(_session.changes, {
        AppTable.products,
        AppTable.sales,
        AppTable.stockMovements,
        AppTable.customers,
        AppTable.customerPayments,
      }) {
    reload();
  }

  final OwnerSession _session;

  @override
  Future<DashboardSummary> fetch() => _session.dashboard.load();
}
