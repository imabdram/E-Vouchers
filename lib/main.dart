import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'app_theme.dart';
import 'change_password_screen.dart';
import 'customer_names.dart';
import 'goal.dart';
import 'instrumented_tab.dart';
import 'login_screen.dart';
import 'screens/app_menu_drawer.dart';
import 'screens/customers/customers_screen.dart';
import 'screens/daily_report_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/monthly_report_screen.dart';
import 'session.dart';
import 'state.dart';

/// Build the offline edition with:
///   flutter build apk --release --dart-define=OFFLINE=true
const bool kOfflineBuild = bool.fromEnvironment('OFFLINE', defaultValue: false);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.white,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));
  runApp(kOfflineBuild ? const OfflineApp() : const EVoucherApp());
}

/// Offline edition: opens straight to the dashboard. No login, no server.
/// Its package id is com.evouchers.app.offline, so it installs beside the
/// online app instead of replacing it.
class OfflineApp extends StatelessWidget {
  const OfflineApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Vouchers Offline',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: HomeShell(offline: true, api: ApiClient(baseUrl: '')),
    );
  }
}

class EVoucherApp extends StatelessWidget {
  const EVoucherApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Vouchers',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const AuthGate(),
    );
  }
}

/// Session gate: login -> (forced password change) -> dashboard.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final SessionController _session;

  @override
  void initState() {
    super.initState();
    _session = SessionController(api: ApiClient())..restore();
  }

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _session,
      builder: (context, _) {
        if (_session.loading) {
          return const Scaffold(
            backgroundColor: AppColors.bg,
            body: Center(
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.brand),
              ),
            ),
          );
        }
        final user = _session.user;
        if (user == null) return LoginScreen(session: _session);
        if (user.mustChangePassword) {
          return ChangePasswordScreen(session: _session, forced: true);
        }
        return HomeShell(
          key: ValueKey(user.id),
          session: _session,
        );
      },
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    this.session,
    this.offline = false,
    this.api,
  });

  final SessionController? session;
  final bool offline;
  final ApiClient? api;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  late final AppState _state;
  late final GoalController _goal;
  late final CustomerNames _names;
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int _tab = 0;

  /// The app now has four sections; History and Settings moved out.
  static const _tabs = [
    (Icons.home_rounded, Icons.home_outlined, 'Home'),
    (Icons.calendar_today_rounded, Icons.calendar_today_outlined, 'Daily'),
    (Icons.insights_rounded, Icons.insights_outlined, 'Monthly'),
    (Icons.people_rounded, Icons.people_outline_rounded, 'Customers'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final userId = widget.offline ? 'local' : widget.session!.user!.id;
    _state = AppState(
      userId: userId,
      api: widget.session?.api ?? widget.api,
      offline: widget.offline,
    )..refresh();
    _goal = GoalController(userId: userId)..load();
    _names = CustomerNames(userId: userId)..load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _state.dispose();
    _goal.dispose();
    _names.dispose();
    super.dispose();
  }

  /// The four tabs, built on demand for [InstrumentedTab].
  Widget _tabBody(int index) {
    switch (index) {
      case 0:
        return InstrumentedTab(
          name: 'home',
          state: _state,
          child: DashboardScreen(
            state: _state,
            goal: _goal,
            onOpenMonthly: () => setState(() => _tab = 2),
            onOpenMenu: () => _scaffoldKey.currentState?.openDrawer(),
          ),
        );
      case 1:
        return InstrumentedTab(
          name: 'daily',
          state: _state,
          child: DailyReportScreen(state: _state),
        );
      case 2:
        return InstrumentedTab(
          name: 'monthly',
          state: _state,
          child: MonthlyReportScreen(state: _state),
        );
      default:
        return InstrumentedTab(
          name: 'customers',
          state: _state,
          child: CustomersScreen(state: _state, names: _names),
        );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _state.refreshQuietly();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _state,
      builder: (context, _) {
        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: AppColors.bg,
          drawer: AppMenuDrawer(
            session: widget.session,
            offline: widget.offline,
          ),
          drawerEnableOpenDragGesture: false,
          body: SafeArea(
            bottom: false,
            // Each tab listens to the data itself. Wrapping only the
            // IndexedStack rebuilt the shell but left a tab showing the values
            // it captured the first time it was built.
            child: IndexedStack(
              index: _tab,
              children: [
                // Only the visible tab is built. The other three stay mounted
                // but are skipped, so a data change costs one tab's summaries
                // rather than four, and first launch does not build the whole
                // app before the home screen appears.
                for (var i = 0; i < _tabs.length; i++)
                  TickerMode(
                    enabled: i == _tab,
                    child: Offstage(
                      offstage: i != _tab,
                      child: _tabBody(i),
                    ),
                  ),
              ],
            ),
          ),
          bottomNavigationBar: _BottomBar(
            items: _tabs,
            current: _tab,
            onChanged: (index) => setState(() => _tab = index),
          ),
        );
      },
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.items,
    required this.current,
    required this.onChanged,
  });

  final List<(IconData, IconData, String)> items;
  final int current;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 7, 10, 6),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: _NavItem(
                    label: items[i].$3,
                    icon: current == i ? items[i].$1 : items[i].$2,
                    selected: current == i,
                    onTap: () => onChanged(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: onTap,
      radius: 30,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(
              color: selected ? AppColors.brandSoft : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Icon(
              icon,
              size: 21,
              color: selected ? AppColors.brand : AppColors.muted,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected ? AppColors.brand : AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}
