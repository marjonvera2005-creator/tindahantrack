import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app_services.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/utils/result.dart';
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

  @override
  void initState() {
    super.initState();
    // A tap on a stock alert pop-up opens that product, including the tap
    // that launched the app.
    _tabs.addListener(_onTab);
    _alertTaps = context.read<AppServices>().notifications.taps;
    _alertTaps.addListener(_openTappedAlert);
    WidgetsBinding.instance.addPostFrameCallback((_) => _openTappedAlert());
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
    _tabs.removeListener(_onTab);
    _tabs.dispose();
    _switch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
                  child: IndexedStack(index: index, children: _screens),
                ),
              ),
              bottomNavigationBar: NavigationBar(
                selectedIndex: index,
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
                  NavigationDestination(
                    icon: Icon(AppIcons.chartBar),
                    label: AppStrings.navReports,
                  ),
                  NavigationDestination(
                    icon: Icon(AppIcons.gear),
                    label: AppStrings.navSettings,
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
