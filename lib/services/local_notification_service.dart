import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../core/theme/app_colors.dart';

/// One phone pop-up for a stock alert.
class AlertPopup {
  const AlertPopup({
    required this.productId,
    required this.notificationId,
    required this.title,
    required this.body,
  });

  final String productId;

  /// The in-app history row; sent back when the owner taps the pop-up.
  final String notificationId;
  final String title;
  final String body;
}

/// Android notifications, behind an interface so tests never touch the
/// platform plugin. Everything here works without internet.
abstract class LocalNotificationService {
  /// Set when the owner taps a pop-up: the in-app notification id.
  /// AppShell opens the product and clears it.
  ValueNotifier<String?> get taps;

  Future<void> show(AlertPopup popup);

  /// True when the app may post notifications (always true below
  /// Android 13 unless the owner turned them off in phone settings).
  Future<bool> areEnabled();

  /// Shows the Android 13+ system prompt. Returns whether it is allowed.
  Future<bool> requestPermission();

  /// Opens this app's notification page in phone settings.
  Future<void> openSettings();

  /// Stable Android id per product, so a newer alert for the same product
  /// replaces the older one in the tray (FNV-1a, 31 bits).
  static int popupIdFor(String productId) {
    var hash = 0x811c9dc5;
    for (final unit in productId.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash & 0x7FFFFFFF;
  }
}

/// Does nothing. Used by tests and when the plugin fails to start.
class SilentNotificationService implements LocalNotificationService {
  SilentNotificationService({this.enabled = true});

  /// What [areEnabled] reports.
  bool enabled;

  /// Pop-ups that would have been shown, for tests.
  final List<AlertPopup> shown = [];
  int permissionRequests = 0;
  int settingsOpened = 0;

  @override
  final ValueNotifier<String?> taps = ValueNotifier<String?>(null);

  @override
  Future<void> show(AlertPopup popup) async => shown.add(popup);

  @override
  Future<bool> areEnabled() async => enabled;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return enabled;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;
}

/// The real Android notifications (flutter_local_notifications).
class PluginNotificationService implements LocalNotificationService {
  PluginNotificationService([FlutterLocalNotificationsPlugin? plugin])
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  static const String channelId = 'stock_alerts';
  static const String channelName = 'Stock alerts';
  static const String channelDescription =
      'Warnings when a product is running low or has run out.';

  /// White-on-transparent icon in android/app/src/main/res/drawable.
  static const String smallIcon = 'ic_stat_alert';

  @override
  final ValueNotifier<String?> taps = ValueNotifier<String?>(null);

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  /// Call once at start-up. Creates the channel and listens for taps,
  /// including the tap that launched the app from the tray.
  Future<void> init() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(smallIcon),
      ),
      onDidReceiveNotificationResponse: (r) => _onTap(r.payload),
    );
    await _android?.createNotificationChannel(
      const AndroidNotificationChannel(
        channelId,
        channelName,
        description: channelDescription,
        importance: Importance.high,
      ),
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      _onTap(launch?.notificationResponse?.payload);
    }
  }

  void _onTap(String? payload) {
    if (payload != null && payload.isNotEmpty) taps.value = payload;
  }

  @override
  Future<void> show(AlertPopup popup) => _plugin.show(
        id: LocalNotificationService.popupIdFor(popup.productId),
        title: popup.title,
        body: popup.body,
        payload: popup.notificationId,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            channelDescription: channelDescription,
            importance: Importance.high,
            priority: Priority.high,
            icon: smallIcon,
            color: AppColors.green700,
            category: AndroidNotificationCategory.status,
          ),
        ),
      );

  @override
  Future<bool> areEnabled() async =>
      await _android?.areNotificationsEnabled() ?? true;

  @override
  Future<bool> requestPermission() async =>
      await _android?.requestNotificationsPermission() ?? true;

  @override
  Future<void> openSettings() async {
    await _android?.openAppNotificationSettings();
  }
}

/// Logs instead of crashing: a failed pop-up must never block a sale.
void logNotificationError(Object error, StackTrace stack) {
  debugPrint('Notification error: $error\n$stack');
}
