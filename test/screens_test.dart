// Layout smoke tests for the five tabs, with real-looking data at phone size.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icc_record_scanner/api.dart';
import 'package:icc_record_scanner/app_theme.dart';
import 'package:icc_record_scanner/screens/daily_report_screen.dart';
import 'package:icc_record_scanner/screens/dashboard_screen.dart';
import 'package:icc_record_scanner/screens/history_screen.dart';
import 'package:icc_record_scanner/screens/monthly_report_screen.dart';
import 'package:icc_record_scanner/screens/settings_screen.dart';
import 'package:icc_record_scanner/session.dart';
import 'package:icc_record_scanner/state.dart';
import 'package:icc_record_scanner/vouchers.dart';

AppState buildState() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final state = AppState()
    ..loading = false
    ..vouchers = [
      Voucher(
        messageId: '1',
        amount: 6,
        receivedAt: today.add(const Duration(hours: 9)),
        customer: '252710000040',
        customerName: 'mfsuser',
        transactionId: 'R1',
      ),
      Voucher(
        messageId: '2',
        amount: 10,
        receivedAt: today.add(const Duration(hours: 12)),
        customer: '252610000001',
        customerName: 'hodan.ali',
        transactionId: 'R2',
      ),
      Voucher(
        messageId: '3',
        amount: 5,
        receivedAt: today.add(const Duration(hours: 15)),
        customer: '252710000040',
        customerName: 'mfsuser',
        transactionId: 'R3',
      ),
      Voucher(
        messageId: '4',
        amount: 25,
        receivedAt: DateTime(today.year, today.month, 2, 10),
        customer: '252710000040',
        customerName: 'mfsuser',
        transactionId: 'R4',
      ),
      Voucher(
        messageId: 'statement:R5',
        amount: 50,
        receivedAt: DateTime(today.year, today.month - 1, 15, 10),
        customer: '252710000040',
        customerName: 'mfsuser',
        transactionId: 'R5',
        source: 'statement',
      ),
    ];
  return state;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(body: screen),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('dashboard renders without a customer section', (tester) async {
    final state = buildState();
    await pumpScreen(
      tester,
      DashboardScreen(
        state: state,
        onOpenMonthly: () {},
        onOpenHistory: () {},
      ),
    );
    expect(find.text('Your e-vouchers'), findsOneWidget);
    expect(find.textContaining('Top customer'), findsNothing);
    expect(find.textContaining('Customers'), findsNothing);
  });

  testWidgets('daily report renders transactions for the day', (tester) async {
    await pumpScreen(tester, DailyReportScreen(state: buildState()));
    expect(find.text('DAILY REPORT'), findsOneWidget);
    expect(find.text('TOTAL'), findsOneWidget);
    expect(find.text('Transactions'), findsOneWidget);
  });

  testWidgets('monthly report renders totals, chart and senders', (tester) async {
    await pumpScreen(tester, MonthlyReportScreen(state: buildState()));
    expect(find.text('MONTHLY REPORT'), findsOneWidget);
    expect(find.text('Daily earnings'), findsOneWidget);
    // Senders replace the old daily breakdown list.
    await tester.scrollUntilVisible(find.text('Senders'), 400);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -260));
    await tester.pumpAndSettle();
    expect(find.text('Senders'), findsOneWidget);
    expect(find.textContaining('Mfsuser'), findsWidgets);
    expect(find.textContaining('Hodan.ali'), findsWidgets);
    expect(find.textContaining('Daily breakdown'), findsNothing);
  });

  testWidgets('history lists all vouchers with You', (tester) async {
    await pumpScreen(tester, HistoryScreen(state: buildState()));
    expect(find.text('All transactions'), findsOneWidget);
    expect(find.text('You'), findsWidgets);
    expect(find.textContaining('mfsuser'), findsNothing);
  });

  testWidgets('settings offers statement import', (tester) async {
    final session = SessionController(api: ApiClient());
    addTearDown(session.dispose);
    await pumpScreen(
      tester,
      SettingsScreen(state: buildState(), session: session),
    );
    expect(find.text('App settings'), findsOneWidget);
    expect(find.text('Import operator statement'), findsOneWidget);
    expect(find.text('Choose statement file'), findsOneWidget);
  });

  testWidgets('offline settings has no account or sign-in', (tester) async {
    await pumpScreen(
      tester,
      SettingsScreen(state: buildState(), offline: true),
    );
    expect(find.text('App settings'), findsOneWidget);
    expect(find.text('Import operator statement'), findsOneWidget);
    expect(find.text('Account'), findsNothing);
    expect(find.textContaining('Signed in'), findsNothing);
  });
}
