import '../../../core/database/app_database.dart';
import '../../../models/category.dart';
import '../../../providers/reloading_provider.dart';
import '../../../session/owner_session.dart';

class CategoryListProvider extends ReloadingProvider<List<CategoryWithCount>> {
  CategoryListProvider(this._session)
    : super(_session.changes, {AppTable.categories, AppTable.products}) {
    reload();
  }

  final OwnerSession _session;

  OwnerSession get session => _session;

  @override
  Future<List<CategoryWithCount>> fetch() => _session.categories.list();
}
