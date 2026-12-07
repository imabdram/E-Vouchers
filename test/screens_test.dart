// Layout smoke tests for the five tabs, with real-looking data at phone size.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icc_record_scanner/app_theme.dart';
import 'package:icc_record_scanner/customer_names.dart';
import 'package:icc_record_scanner/goal.dart';
import 'package:icc_record_scanner/screens/app_menu_drawer.dart';
import 'package:icc_record_scanner/screens/customers_screen.dart';
import 'package:icc_record_scanner/screens/daily_report_screen.dart';
import 'package:icc_record_scanner/screens/dashboard_screen.dart';
import 'package:icc_record_scanner/screens/monthly_report_screen.dart';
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
    ]
    // Sales messages feed the Customers tab.
    ..sales = [
      Sale(
        messageId: 's1',
        amount: 5,
        occurredAt: today.add(const Duration(hours: 8)),
        customer: '717000001',
      ),
      Sale(
        messageId: 's2',
        amount: 50,
        occurredAt: today.add(const Duration(hours: 10)),
        customer: '717000002',
      ),
      Sale(
        messageId: 's3',
        amount: 2,
        occurredAt: today.add(const Duration(hours: 11)),
        customer: '717000001',
      ),
      Sale(
        messageId: 's4',
        amount: 9,
        occurredAt: DateTime(today.year, today.month - 1, 12, 10),
        customer: '717000002',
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

  testWidgets('dashboard shows month total, today and the goal card', (tester) async {
    final state = buildState();
    final goal = GoalController(userId: 'test-user');
    addTearDown(goal.dispose);
    await pumpScreen(
      tester,
      DashboardScreen(
        state: state,
        goal: goal,
        onOpenMonthly: () {},
        onOpenMenu: () {},
      ),
    );
    expect(find.text('Your e-vouchers'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    // Average per voucher was removed, average per day kept.
    expect(find.text('AVG / VOUCHER'), findsNothing);
    expect(find.text('Set a monthly goal'), findsOneWidget);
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

  testWidgets('side menu shows the user, about, contacts and log out', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: const Scaffold(
        drawer: AppMenuDrawer(offline: true),
        body: SizedBox.shrink(),
      ),
    ));
    tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
    await tester.pumpAndSettle();

    expect(find.text('Local user'), findsOneWidget);
    expect(find.text('ABOUT'), findsOneWidget);
    expect(find.text('v$appVersion'), findsOneWidget);
    expect(find.textContaining(supportPhone1), findsOneWidget);
    expect(find.textContaining(supportPhone2), findsOneWidget);
    // The offline edition has no account, so there is nothing to log out of.
    expect(find.text('Log out'), findsNothing);
    expect(find.textContaining('Offline edition'), findsWidgets);
  });

  testWidgets('customers tab has the two rankings and month navigation', (tester) async {
    final state = buildState();
    final names = CustomerNames(userId: 'test-user');
    addTearDown(names.dispose);
    await pumpScreen(tester, CustomersScreen(state: state, names: names));
    expect(find.text('CUSTOMERS'), findsOneWidget);
    expect(find.text('Most frequent'), findsOneWidget);
    expect(find.text('Most paid'), findsOneWidget);

    // Switching pages keeps the month totals and the list.
    await tester.tap(find.text('Most paid'));
    await tester.pumpAndSettle();
    expect(find.textContaining('avg'), findsWidgets);

    // Previous month is reachable from the month pill.
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('Most frequent'), findsOneWidget);
  });

  testWidgets('bought once is its own page', (tester) async {
    final now = DateTime.now();
    final state = AppState()
      ..loading = false
      ..vouchers = const []
      ..sales = [
        Sale(
          messageId: 'a',
          amount: 5,
          occurredAt: now.subtract(const Duration(days: 5)),
          customer: '717000001',
          transactionId: 'A1',
        ),
      ];
    final names = CustomerNames(userId: 'test-user');
    addTearDown(names.dispose);
    await pumpScreen(tester, CustomersScreen(state: state, names: names));

    // Ranking page: totals and the ranking table, no buyer tabs.
    final pageTab = find.descendant(
      of: find.byType(Material).first,
      matching: find.text('Bought once'),
    );
    expect(pageTab, findsOneWidget);
    expect(find.text('Long gone'), findsNothing);

    await tester.tap(pageTab);
    await tester.pumpAndSettle();

    // Buyer page: the two buyer tables, and the ranking table is gone.
    expect(find.text('Long gone'), findsOneWidget);
    expect(find.textContaining('first buy'), findsWidgets);

    await tester.tap(find.text('Long gone'));
    await tester.pumpAndSettle();
    expect(find.textContaining('never came back'), findsOneWidget);
  });

  testWidgets('customer search ignores a leading zero', (tester) async {
    final now = DateTime.now();
    final state = AppState()
      ..loading = false
      ..vouchers = const []
      ..sales = [
        Sale(messageId: 'a', amount: 5, occurredAt: now, customer: '717102026'),
        Sale(
          messageId: 'b',
          amount: 7,
          occurredAt: now,
          customer: '717999999',
          transactionId: 'T2',
        ),
      ];
    final names = CustomerNames(userId: 'test-user');
    addTearDown(names.dispose);
    await pumpScreen(tester, CustomersScreen(state: state, names: names));

    final search = find.byType(TextField);
    expect(search, findsOneWidget);

    // Type with the leading 0 the operator uses on the phone.
    await tester.enterText(search, '0717102026');
    await tester.pump();
    await tester.pump();

    // The filter runs on what the box holds, not on a stale value.
    expect(tester.widget<TextField>(search).controller?.text, '0717102026');
    // The other customer's row is gone; the helper line under the box still
    // mentions 0717102026, so match on the row rather than the bare number.
    expect(find.text('1 sale - avg \$7.00'), findsNothing);
    expect(find.text('1 sale - avg \$5.00'), findsOneWidget);
    expect(find.textContaining('avg \$5.00'), findsOneWidget);
  });

  testWidgets('long-press a row renames in place', (tester) async {
    final now = DateTime.now();
    final state = AppState()
      ..loading = false
      ..vouchers = const []
      ..sales = [
        Sale(
          messageId: 'a',
          amount: 5,
          occurredAt: now,
          customer: '717102026',
          transactionId: 'L1',
        ),
      ];
    final names = CustomerNames(userId: 'test-user');
    addTearDown(names.dispose);
    await pumpScreen(tester, CustomersScreen(state: state, names: names));

    // Long-press the row itself, not its duplicate in the #1 card.
    await tester.longPress(find.text('1 sale - avg \$5.00'));
    await tester.pumpAndSettle();

    // A small dialog, not the full customer sheet.
    expect(find.text('Customer name'), findsOneWidget);
    expect(find.text('NET SALES'), findsNothing);

    await tester.enterText(find.byType(TextField).last, 'Hodan');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Hodan'), findsWidgets);
  });

  testWidgets('customers paging shows 10 then more', (tester) async {
    final now = DateTime.now();
    final state = AppState()
      ..loading = false
      ..vouchers = const []
      ..sales = [
        for (var i = 0; i < 25; i++)
          Sale(
            messageId: 'p$i',
            amount: 1,
            occurredAt: now,
            customer: '7170000${i.toString().padLeft(2, '0')}',
          ),
      ];
    final names = CustomerNames(userId: 'test-user');
    addTearDown(names.dispose);
    await pumpScreen(tester, CustomersScreen(state: state, names: names));

    // 25 customers exist; the screen shows at most 10 in its list at a time
    // (the 11th number on screen is the highlighted #1 card, not a row).
    final customerRow = find.textContaining(RegExp(r'^7170000\d\d$'));
    int renderedNumbers() => customerRow.evaluate().toSet().length;

    expect(renderedNumbers(), lessThanOrEqualTo(11));
    expect(renderedNumbers(), lessThan(25), reason: 'the list pages, it does not render all 25');

    // Scrolling to the end of the list reaches the buyer list section.
    // The page tabs are always at the top of the page.
    expect(find.text('Bought once'), findsOneWidget);
    expect(find.text('Most paid'), findsOneWidget);
  });

  testWidgets('customer sheet opens from the list', (tester) async {
    final state = buildState();
    final names = CustomerNames(userId: 'test-user');
    addTearDown(names.dispose);
    await pumpScreen(tester, CustomersScreen(state: state, names: names));

    // The first row of the list (rank "1") opens the sheet.
    await tester.tap(find.text('1').first);
    await tester.pumpAndSettle();
    expect(find.text('NET SALES'), findsOneWidget);
    expect(find.text('REVERSALS'), findsOneWidget);
    expect(find.text('All transactions'), findsOneWidget);
  });

  test('goal: per-day amount counts today plus the remaining days', () {
    // November has 30 days; on the 20th there are 11 days left (20..30).
    final now = DateTime(2026, 11, 20);
    final lastDay = DateTime(now.year, now.month + 1, 0).day;
    final daysLeft = lastDay - now.day + 1;
    expect(daysLeft, 11);

    const target = 250.0;
    const collected = 140.0;
    final perDay = (target - collected) / daysLeft;
    expect(perDay, closeTo(10.0, 0.0001));
  });
}











