import '../core/storage/key_value_store.dart';

/// The account this phone belongs to.
class DeviceOwner {
  const DeviceOwner({required this.userId, required this.email});

  final String userId;
  final String email;
}

/// Remembers who is signed in on this phone, independent of Supabase.
///
/// Why: Supabase access tokens expire after about an hour. When the app
/// opens offline after that, Supabase cannot refresh the token and reports
/// no session. The store must keep working offline, so "signed in" is
/// decided by this record. The Supabase session is only needed for syncing.
class DeviceOwnerStore {
  DeviceOwnerStore(this._store);

  final KeyValueStore _store;

  static const _kUserId = 'owner_user_id';
  static const _kEmail = 'owner_email';

  Future<DeviceOwner?> read() async {
    final id = await _store.read(_kUserId);
    if (id == null || id.isEmpty) return null;
    return DeviceOwner(userId: id, email: await _store.read(_kEmail) ?? '');
  }

  Future<void> save(DeviceOwner owner) async {
    await _store.write(_kUserId, owner.userId);
    await _store.write(_kEmail, owner.email);
  }

  Future<void> clear() async {
    await _store.delete(_kUserId);
    await _store.delete(_kEmail);
  }
}
