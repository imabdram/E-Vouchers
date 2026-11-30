import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'app_theme.dart';
import 'change_password_screen.dart';
import 'login_screen.dart';
import 'screens/daily_report_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/history_screen.dart';
import 'screens/monthly_report_screen.dart';
import 'screens/settings_screen.dart';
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
class OfflineApp extends StatelessWidget {
  const OfflineApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Vouchers Offline',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const HomeShell(offline: true),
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
  });

  final SessionController? session;
  final bool offline;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  late final AppState _state;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _state = AppState(
      userId: widget.offline ? 'local' : widget.session!.user!.id,
      api: widget.session?.api,
      offline: widget.offline,
    )..refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _state.dispose();
    super.dispose();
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
          backgroundColor: AppColors.bg,
          body: SafeArea(
            bottom: false,
            child: IndexedStack(
              index: _tab,
              children: [
                DashboardScreen(
                  state: _state,
                  onOpenMonthly: () => setState(() => _tab = 2),
                  onOpenHistory: () => setState(() => _tab = 3),
                ),
                DailyReportScreen(state: _state),
                MonthlyReportScreen(state: _state),
                HistoryScreen(state: _state),
                SettingsScreen(
                  state: _state,
                  session: widget.session,
                  offline: widget.offline,
                ),
              ],
            ),
          ),
          bottomNavigationBar: _BottomBar(
            current: _tab,
            onChanged: (index) => setState(() => _tab = index),
          ),
        );
      },
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.current, required this.onChanged});

  final int current;
  final ValueChanged<int> onChanged;

  static const _items = [
    (Icons.home_rounded, Icons.home_outlined, 'Home'),
    (Icons.calendar_today_rounded, Icons.calendar_today_outlined, 'Daily'),
    (Icons.insights_rounded, Icons.insights_outlined, 'Monthly'),
    (Icons.history_rounded, Icons.history_toggle_off, 'History'),
    (Icons.settings_rounded, Icons.settings_outlined, 'Settings'),
  ];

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
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: _NavItem(
                    label: _items[i].$3,
                    icon: current == i ? _items[i].$1 : _items[i].$2,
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
