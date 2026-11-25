import '../core/constants/app_constants.dart';
import '../core/database/app_database.dart';
import '../core/database/daos/meta_dao.dart';
import '../core/database/daos/settings_dao.dart';
import '../core/events/local_change_bus.dart';
import '../core/utils/result.dart';
import '../models/store_settings.dart';
import 'repository_support.dart';

/// Store name and preferences. Saved on the phone first, uploaded later.
class SettingsRepository {
  SettingsRepository({
    required this.database,
    required this.ownerId,
    required this.changes,
    DateTime Function()? now,
    this.dao = const SettingsDao(),
  }) : _now = now ?? DateTime.now;

  final AppDatabase database;
  final String ownerId;
  final LocalChangeBus changes;
  final SettingsDao dao;
  final DateTime Function() _now;

  static const _meta = MetaDao();
  static const _ownerPhotoKey = 'owner_photo_path';

  /// The owner's photo file on this phone (not uploaded), or null.
  Future<String?> ownerPhotoPath() async {
    final v = await _meta.get(database.db, _ownerPhotoKey);
    return (v == null || v.isEmpty) ? null : v;
  }

  Future<void> setOwnerPhotoPath(String? path) =>
      _meta.set(database.db, _ownerPhotoKey, path ?? '');

  static const _quickSaleKey = 'quick_sale';

  /// Quick sale (this phone): finish a sale from the scanner without the
  /// confirm step. Off until the owner turns it on.
  Future<bool> quickSale() async =>
      await _meta.get(database.db, _quickSaleKey) == '1';

  Future<void> setQuickSale(bool on) =>
      _meta.set(database.db, _quickSaleKey, on ? '1' : '0');

  /// Null until the owner finishes store setup on this phone.
  Future<StoreSettings?> load() => dao.find(database.db, ownerId);

  /// First-time setup: saves the store name.
  Future<Result<StoreSettings>> createStore(String storeName) =>
      guardDb(() async {
        final name = cleanName(storeName);
        if (!_validName(name)) return const Err(AppFailure.invalidInput);
        final existing = await dao.find(database.db, ownerId);
        if (existing != null) return Ok(existing);

        final now = _now();
        final settings = StoreSettings(
          ownerId: ownerId,
          storeName: name,
          createdAt: now,
          updatedAt: now,
        );
        await dao.insert(database.db, settings);
        changes.emit({AppTable.settings});
        return Ok(settings);
      });

  Future<Result<StoreSettings>> renameStore(String storeName) =>
      _edit((s) => s.copyWith(storeName: cleanName(storeName)),
          validate: (s) => _validName(s.storeName));

  Future<Result<StoreSettings>> setAlertPreferences({
    bool? notifyLowStock,
    bool? notifyOutOfStock,
  }) =>
      _edit((s) => s.copyWith(
            notifyLowStock: notifyLowStock,
            notifyOutOfStock: notifyOutOfStock,
          ));

  Future<Result<StoreSettings>> _edit(
    StoreSettings Function(StoreSettings) change, {
    bool Function(StoreSettings)? validate,
  }) =>
      guardDb(() async {
        final current = await dao.find(database.db, ownerId);
        if (current == null) return const Err(AppFailure.notFound);
        final changed = change(current);
        if (validate != null && !validate(changed)) {
          return const Err(AppFailure.invalidInput);
        }
        final updated = changed.copyWith(
          updatedAt: _now(),
          sync: current.sync.edited(),
        );
        await dao.update(database.db, updated);
        changes.emit({AppTable.settings});
        return Ok(updated);
      });

  static final RegExp _letter = RegExp(r'\p{L}', unicode: true);

  /// 1 to 60 characters with at least one letter ("10" is refused,
  /// "Tindahan 2" and "7-Eleven" are fine).
  static bool isValidStoreName(String name) {
    final clean = cleanName(name);
    return clean.isNotEmpty &&
        clean.length <= AppConstants.storeNameMax &&
        _letter.hasMatch(clean);
  }

  static bool _validName(String name) => isValidStoreName(name);
}
