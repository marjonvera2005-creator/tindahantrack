import 'core/storage/key_value_store.dart';
import 'services/auth_service.dart';
import 'services/backup_service.dart';
import 'services/connectivity_service.dart';
import 'services/device_owner_store.dart';
import 'services/local_notification_service.dart';
import 'services/pin_service.dart';
import 'services/product_image_store.dart';
import 'sync/sync_api.dart';

/// Long-lived objects built once in main.dart and shared with the widget tree.
class AppServices {
  AppServices({
    required this.keyValueStore,
    required this.authService,
    PinService? pinService,
    ProductImageStore? imageStore,
    LocalNotificationService? notifications,
    ConnectivityService? connectivity,
    this.syncApi,
    BackupService? backups,
  })  : ownerStore = DeviceOwnerStore(keyValueStore),
        pinService = pinService ?? PinService(keyValueStore),
        imageStore = imageStore ?? ProductImageStore(),
        notifications = notifications ?? SilentNotificationService(),
        connectivity = connectivity ?? FixedConnectivity(),
        backups = backups ?? BackupService();

  final KeyValueStore keyValueStore;
  final AuthService authService;
  final DeviceOwnerStore ownerStore;
  final PinService pinService;
  final ProductImageStore imageStore;

  /// Phone pop-ups for stock alerts. Silent in tests.
  final LocalNotificationService notifications;

  /// Online/offline, confirmed with a probe.
  final ConnectivityService connectivity;

  /// Supabase calls for backup. Null in tests (sync off).
  final SyncApi? syncApi;

  /// Backup files (save, check, restore).
  final BackupService backups;
}
