import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'services/language_store.dart';
import 'app_services.dart';
import 'core/storage/key_value_store.dart';
import 'core/supabase/supabase_config.dart';
import 'core/theme/app_theme.dart';
import 'features/authentication/screens/config_missing_screen.dart';
import 'providers/app_lock_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/session_provider.dart';
import 'services/auth_service.dart';
import 'services/connectivity_service.dart';
import 'services/local_notification_service.dart';
import 'sync/sync_api.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // A store counter app is used one-handed and upright.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  // No grey system scrim behind the Android back/home buttons: the app's
  // own background (green bottom bar, or warm white) shows through.
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // Refuse to start without settings, or with a forbidden secret key.
  final problem = SupabaseConfig.validate();
  if (problem != null) {
    runApp(
      MaterialApp(
        theme: AppTheme.light(),
        debugShowCheckedModeBanner: false,
        home: ConfigMissingScreen(problem: problem),
      ),
    );
    return;
  }

  // Works offline: a saved session is restored from the phone; if it has
  // expired, Supabase retries the refresh later without blocking start-up.
  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );

  // Stock alert pop-ups. A failure here must never stop the app opening;
  // alerts are still saved in the in-app list.
  LocalNotificationService notifications;
  try {
    final plugin = PluginNotificationService();
    await plugin.init();
    notifications = plugin;
  } catch (e, s) {
    logNotificationError(e, s);
    notifications = SilentNotificationService();
  }

  // Online only when Supabase actually answers (docs section 10.1).
  final connectivity = ProbingConnectivity(
    supabaseUrl: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  )..start();
  final syncApi = SupabaseSyncApi(Supabase.instance.client);

  final services = AppServices(
    keyValueStore: SecureKeyValueStore(),
    authService: SupabaseAuthService(Supabase.instance.client.auth),
    notifications: notifications,
    connectivity: connectivity,
    syncApi: syncApi,
  );
  // Before the first screen, so it opens in the owner's language.
  await LanguageStore(services.keyValueStore).load();

  final auth = AuthProvider(
    authService: services.authService,
    ownerStore: services.ownerStore,
    pinService: services.pinService,
  );
  final lock = AppLockProvider(services.pinService);

  // After sign-in or sign-out, reload PIN state for the new owner.
  var lastStatus = AuthStatus.loading;
  auth.addListener(() {
    final previous = lastStatus;
    lastStatus = auth.status;
    if (previous != AuthStatus.loading && previous != auth.status) {
      lock.reload();
    }
  });

  // Opens the signed-in owner's SQLite database (created on first use).
  final session = SessionProvider(
    auth: auth,
    notifier: notifications,
    syncApi: syncApi,
    connectivity: connectivity,
  );

  runApp(
    TindahanTrackApp(
      services: services,
      auth: auth,
      lock: lock,
      session: session,
    ),
  );
  await Future.wait([auth.init(), lock.init()]);
  await session.init();
}
