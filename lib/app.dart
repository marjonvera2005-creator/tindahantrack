import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'app_services.dart';
import 'core/constants/app_constants.dart';
import 'core/theme/app_colors.dart';
import 'core/constants/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/app_logo.dart';
import 'core/widgets/error_state.dart';
import 'features/authentication/screens/new_password_screen.dart';
import 'features/authentication/screens/pin_lock_screen.dart';
import 'features/authentication/screens/pin_setup_screen.dart';
import 'features/authentication/screens/store_setup_screen.dart';
import 'features/authentication/screens/welcome_screen.dart';
import 'features/notifications/screens/notification_permission_screen.dart';
import 'features/shell/app_shell.dart';
import 'providers/app_lock_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/session_provider.dart';

/// The app's main navigator (the reset link closes sign-in screens).
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

class TindahanTrackApp extends StatelessWidget {
  const TindahanTrackApp({
    super.key,
    required this.services,
    required this.auth,
    required this.lock,
    required this.session,
  });

  final AppServices services;
  final AuthProvider auth;
  final AppLockProvider lock;
  final SessionProvider session;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AppServices>.value(value: services),
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<AppLockProvider>.value(value: lock),
        ChangeNotifierProvider<SessionProvider>.value(value: session),
      ],
      // A new language rebuilds every screen (and returns to Home).
      child: ValueListenableBuilder<AppLanguage>(
        valueListenable: AppStrings.language,
        builder: (context, language, _) => MaterialApp(
          key: ValueKey(language),
          navigatorKey: appNavigatorKey,
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          themeMode: ThemeMode.light,
          // Layouts are designed and tested up to 130% system font size.
          // The PIN lock sits above the navigator so no open screen can
          // stay visible behind it.
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Stack(
              children: [
                child!,
                const _LockOverlay(),
                const _RecoveryOverlay(),
              ],
            ),
          ),
          home: const RootGate(),
        ),
      ),
    );
  }
}

/// Picks the first screen: setup steps for a new phone, otherwise the tabs.
class RootGate extends StatelessWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final lock = context.watch<AppLockProvider>();
    final session = context.watch<SessionProvider>();

    if (auth.status == AuthStatus.loading || !lock.ready) {
      return const _Splash();
    }
    if (auth.status == AuthStatus.signedOut) {
      return const WelcomeScreen();
    }
    switch (session.state) {
      case SessionState.idle:
      case SessionState.opening:
        return const _Splash();
      case SessionState.failed:
        return Scaffold(
          body: ErrorState(
            title: AppStrings.sessionOpenFailedTitle,
            message: AppStrings.sessionOpenFailedMessage,
            details: session.error,
            onRetry: session.retry,
          ),
        );
      case SessionState.ready:
        break;
    }
    if (session.needsStoreSetup) {
      return const StoreSetupScreen();
    }
    if (!lock.offerDone) {
      return const PinSetupScreen(mode: PinSetupMode.onboarding);
    }
    if (session.needsNotificationPrompt) {
      return const NotificationPermissionScreen();
    }
    return const AppShell();
  }
}

class _LockOverlay extends StatelessWidget {
  const _LockOverlay();

  @override
  Widget build(BuildContext context) {
    final signedIn = context.select<AuthProvider, bool>(
      (a) => a.status == AuthStatus.signedIn,
    );
    final locked = context.select<AppLockProvider, bool>(
      (l) => l.ready && l.locked,
    );
    if (!signedIn || !locked) return const SizedBox.shrink();
    // Own navigator so the "Forgot PIN?" dialog opens above the lock screen.
    // It must not share the app navigator's HeroController.
    return Positioned.fill(
      child: HeroControllerScope.none(
        child: Navigator(
          onGenerateRoute: (_) =>
              MaterialPageRoute<void>(builder: (_) => const PinLockScreen()),
        ),
      ),
    );
  }
}

/// Shown when Supabase's "Reset password" link opens the app.
class _RecoveryOverlay extends StatelessWidget {
  const _RecoveryOverlay();

  @override
  Widget build(BuildContext context) {
    final recovering = context.select<AuthProvider, bool>(
      (a) => a.recovery != null,
    );
    if (!recovering) return const SizedBox.shrink();
    return Positioned.fill(
      child: HeroControllerScope.none(
        child: Navigator(
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (_) => NewPasswordScreen(
              onDone: () => appNavigatorKey.currentState
                  ?.popUntil((route) => route.isFirst),
            ),
          ),
        ),
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return const AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.bgHeader,
        body: Center(child: AppLogo(size: 180)),
      ),
    );
  }
}
