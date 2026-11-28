import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app_services.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/database/app_database.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/result.dart';
import '../../providers/app_lock_provider.dart';
import '../../providers/session_provider.dart';
import '../dashboard/screens/dashboard_screen.dart';
import '../products/screens/product_detail_screen.dart';
import '../products/screens/product_list_screen.dart';
import '../reports/screens/reports_screen.dart';
import '../sales/screens/sales_history_screen.dart';
import '../settings/screens/settings_screen.dart';

/// Which bottom tab is showing. Screens inside the shell use it to jump to
/// another tab (for example "See all" on Home).
///
/// It remembers the tabs visited, so the back arrow (and the phone's Back
/// button) returns to the previous tab, then Home, before leaving the app.
class ShellTabs extends ValueNotifier<int> {
  ShellTabs() : super(home);

  static const int home = 0;
  static const int products = 1;
  static const int sales = 2;
  static const int reports = 3;
  static const int settings = 4;

  final List<int> _history = [];
  bool _goingBack = false;

  @override
  set value(int tab) {
    if (tab == super.value) return;
    if (!_goingBack) {
      _history
        ..remove(super.value)
        ..add(super.value);
      if (_history.length > 8) _history.removeAt(0);
    }
    super.value = tab;
  }

  /// True when Back should change tabs instead of closing the app.
  bool get canGoBack => value != home || _history.isNotEmpty;

  /// The previous tab, or Home.
  void back() {
    _goingBack = true;
    while (_history.isNotEmpty && _history.last == value) {
      _history.removeLast();
    }
    value = _history.isNotEmpty ? _history.removeLast() : home;
    if (value == home) _history.clear();
    _goingBack = false;
  }
}

/// The ← on a tab's top bar: back to the previous tab. On a screen that was
/// opened on top of another, it is the normal back arrow.
class TabBackButton extends StatelessWidget {
  const TabBackButton({super.key});

  @override
  Widget build(BuildContext context) {
    if (Navigator.of(context).canPop()) return const BackButton();
    return IconButton(
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
      icon: const Icon(Icons.arrow_back),
      onPressed: () => context.read<ShellTabs>().back(),
    );
  }
}

/// Main screen after setup: five tabs with a dark green bottom bar.
///
/// IndexedStack keeps each tab's scroll position and state when switching.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell>
    with SingleTickerProviderStateMixin {
  final _tabs = ShellTabs();

  /// Gentle fade-and-rise when switching tabs.
  late final AnimationController _switch = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: 1,
  );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _switch,
    curve: Curves.easeOutCubic,
  );
  late final Animation<Offset> _rise = Tween(
    begin: const Offset(0, 0.015),
    end: Offset.zero,
  ).animate(_fade);
  int _shown = ShellTabs.home;

  void _onTab() {
    if (_tabs.value == _shown) return;
    _shown = _tabs.value;
    if (MediaQuery.of(context).disableAnimations) return;
    _switch.forward(from: 0.35);
  }

  late final ValueNotifier<String?> _alertTaps;

  static const _screens = <Widget>[
    DashboardScreen(),
    ProductListScreen(),
    SalesHistoryScreen(),
    ReportsScreen(),
    SettingsScreen(),
  ];

  /// Staff mode: Home, Products and Sales only (same tab numbers).
  static const _staffScreens = <Widget>[
    DashboardScreen(),
    ProductListScreen(),
    SalesHistoryScreen(),
  ];

  StreamSubscription<Set<AppTable>>? _staffChanges;

  /// Back on screen: fetch the other phone's changes (new prices, staff)
  /// right away instead of waiting for the next timed sync.
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onResume: () {
      final session = context.read<SessionProvider>();
      if (session.hasSession) unawaited(session.session.sync.sync());
    },
  );

  /// A removed staff member is sent back to the PIN screen at once, also
  /// when the removal arrives from the other phone.
  Future<void> _checkStaffStillActive() async {
    final lock = context.read<AppLockProvider>();
    final staff = lock.staff;
    final session = context.read<SessionProvider>();
    if (staff == null || !session.hasSession) return;
    final now = await session.session.staff.find(staff.id);
    if (now == null || !now.isActive) lock.lockNow();
  }

  @override
  void initState() {
    super.initState();
    // A tap on a stock alert pop-up opens that product, including the tap
    // that launched the app.
    _tabs.addListener(_onTab);
    _alertTaps = context.read<AppServices>().notifications.taps;
    _alertTaps.addListener(_openTappedAlert);
    WidgetsBinding.instance.addPostFrameCallback((_) => _openTappedAlert());
    _lifecycle; // starts listening
    final session = context.read<SessionProvider>();
    if (session.hasSession) {
      _staffChanges = session.session.changes
          .watch({AppTable.staff})
          .listen((_) => _checkStaffStillActive());
    }
  }

  Future<void> _openTappedAlert() async {
    final id = _alertTaps.value;
    if (id == null || !mounted) return;
    _alertTaps.value = null;
    final session = context.read<SessionProvider>();
    if (!session.hasSession) return;
    final result = await session.session.notifications.markRead(id);
    if (!mounted) return;
    if (result case Ok(value: final alert?)) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ProductDetailScreen(productId: alert.productId),
        ),
      );
    }
  }

  @override
  void dispose() {
    _alertTaps.removeListener(_openTappedAlert);
    _staffChanges?.cancel();
    _lifecycle.dispose();
    _tabs.removeListener(_onTab);
    _tabs.dispose();
    _switch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final staffName = context.select<AppLockProvider, String?>(
      (l) => l.staff?.name,
    );
    // Staff tabs are the owner's first three, so a tab past the end (Reports
    // or Settings left open before locking) shows Home instead.
    final staff = staffName != null;
    final maxTab = staff ? ShellTabs.sales : ShellTabs.settings;
    return ChangeNotifierProvider<ShellTabs>.value(
      value: _tabs,
      // Light Android back/home buttons over the green bottom bar.
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          systemNavigationBarColor: AppColors.bgHeader,
          systemNavigationBarDividerColor: Colors.transparent,
          systemNavigationBarContrastEnforced: false,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        child: ValueListenableBuilder<int>(
          valueListenable: _tabs,
          builder: (context, index, _) => PopScope(
            // Back goes to the previous tab, then Home, then closes.
            canPop: !_tabs.canGoBack,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _tabs.back();
            },
            child: Scaffold(
              body: FadeTransition(
                opacity: _fade,
                child: SlideTransition(
                  position: _rise,
                  child: IndexedStack(
                    // A new stack when the mode changes, so no owner screen
                    // state carries into staff mode or back.
                    key: ValueKey(staff),
                    index: index > maxTab ? ShellTabs.home : index,
                    children: staff ? _staffScreens : _screens,
                  ),
                ),
              ),
              bottomNavigationBar: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (staff) _StaffBar(name: staffName),
                  NavigationBar(
                selectedIndex: index > maxTab ? ShellTabs.home : index,
                onDestinationSelected: (i) => _tabs.value = i,
                destinations: [
                  NavigationDestination(
                    icon: Icon(AppIcons.house),
                    label: AppStrings.navHome,
                  ),
                  NavigationDestination(
                    icon: Icon(AppIcons.package),
                    label: AppStrings.navProducts,
                  ),
                  NavigationDestination(
                    icon: Icon(AppIcons.receipt),
                    label: AppStrings.navSales,
                  ),
                  if (!staff) ...[
                  NavigationDestination(
                    icon: Icon(AppIcons.chartBar),
                    label: AppStrings.navReports,
                  ),
                  NavigationDestination(
                    icon: Icon(AppIcons.gear),
                    label: AppStrings.navSettings,
                  ),
                  ],
                ],
              ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown above the tabs in staff mode: who is using the app, and a Lock
/// button to hand the phone back to the owner.
class _StaffBar extends StatelessWidget {
  const _StaffBar({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.selectedTint,
      child: SafeArea(
        top: false,
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.xs,
            AppSpacing.sm,
            AppSpacing.xs,
          ),
          child: Row(
            children: [
              const Icon(Icons.badge_outlined, size: 20),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  AppStrings.staffModeBar(name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.label,
                ),
              ),
              TextButton.icon(
                onPressed: () => context.read<AppLockProvider>().lockNow(),
                icon: const Icon(Icons.lock_outline, size: 18),
                label: Text(AppStrings.staffLock),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
