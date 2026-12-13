// Layout smoke tests for the five tabs, with real-looking data at phone size.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icc_record_scanner/app_theme.dart';
import 'package:icc_record_scanner/customer_names.dart';
import 'package:icc_record_scanner/goal.dart';
import 'package:icc_record_scanner/screens/app_menu_drawer.dart';
import 'package:icc_record_scanner/screens/customers/customers_screen.dart';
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

    // Money in and money out are shown as two differently named tiles.
    expect(find.text('Vouchers today'), findsOneWidget);
    expect(find.text('Sales today'), findsOneWidget);
  });

  testWidgets('daily report shows vouchers and sales side by side', (tester) async {
    await pumpScreen(tester, DailyReportScreen(state: buildState()));
    expect(find.text('DAILY REPORT'), findsOneWidget);
    // The day's two kinds of money, clearly labelled.
    expect(find.text('E-vouchers'), findsOneWidget);
    expect(find.text('Sales'), findsOneWidget);
    expect(find.text('Transactions'), findsOneWidget);
  });

  testWidgets('daily report updates the sales figure with the date', (tester) async {
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    final state = AppState()
      ..loading = false
      ..vouchers = const []
      ..sales = [
        Sale(
          messageId: 'a',
          amount: 42,
          occurredAt: yesterday,
          customer: '717000001',
          transactionId: 'Y1',
        ),
      ];
    await pumpScreen(tester, DailyReportScreen(state: state));
    // Today has no sales.
    expect(find.text('0 sold'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pumpAndSettle();
    // Yesterday's 42 does.
    expect(find.text('1 sold'), findsOneWidget);
    expect(find.textContaining('42.00'), findsWidgets);
  });

  testWidgets('monthly report renders totals, chart and senders', (tester) async {
    await pumpScreen(tester, MonthlyReportScreen(state: buildState()));
    expect(find.text('MONTHLY REPORT'), findsOneWidget);
    // E-vouchers and airtime sales are two named groups.
    expect(find.text('E-vouchers received'), findsOneWidget);
    expect(find.text('Airtime sold to customers'), findsOneWidget);
    expect(find.text('Total sales'), findsOneWidget);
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

  testWidgets('customers has four flat views and month navigation', (tester) async {
    final state = buildState();
    final names = CustomerNames(userId: 'test-user');
    addTearDown(names.dispose);
    await pumpScreen(tester, CustomersScreen(state: state, names: names));

    expect(find.text('CUSTOMERS'), findsWidgets);
    // One selector, four views, no second tab bar anywhere.
    // Labels wrap over two lines on a narrow phone, so match the words.
    expect(find.textContaining('Top\nPayers'), findsOneWidget);
    expect(find.textContaining('Most\nFrequent'), findsOneWidget);
    expect(find.text('New'), findsOneWidget);
    expect(find.textContaining('Long\nGone'), findsOneWidget);

    // The ranking view shows the month summary.
    expect(find.text('NET SALES'), findsOneWidget);
    expect(find.text('CUSTOMERS'), findsNWidgets(2));
    await tester.tap(find.textContaining('Most\nFrequent'));
    await tester.pumpAndSettle();
    expect(find.text('NET SALES'), findsOneWidget);

    // Month arrows move the month and back.
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Past month'), findsOneWidget);
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.textContaining('This month'), findsOneWidget);
  });

  testWidgets('new and long gone explain their rule in readable text', (tester) async {
    final state = buildState();
    final names = CustomerNames(userId: 'test-user');
    addTearDown(names.dispose);
    await pumpScreen(tester, CustomersScreen(state: state, names: names));

    await tester.tap(find.text('New'));
    await tester.pumpAndSettle();
    expect(find.textContaining('not in the 90 days before'), findsOneWidget);
    // The summary card belongs to the ranking views only.
    expect(find.text('NET SALES'), findsNothing);

    await tester.tap(find.textContaining('Long\nGone'));
    await tester.pumpAndSettle();
    expect(find.textContaining('then bought once this month'), findsOneWidget);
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

    await tester.enterText(search, '0717102026');
    await tester.pump();
    await tester.pump();

    expect(find.text('717999999'), findsNothing);
    expect(find.text('717102026'), findsWidgets);

    // The clear button empties the box and the list comes back.
    expect(find.byTooltip('Clear search'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('717999999'), findsWidgets);
  });

  testWidgets('customer search with no match explains itself', (tester) async {
    final state = buildState();
    final names = CustomerNames(userId: 'test-user');
    addTearDown(names.dispose);
    await pumpScreen(tester, CustomersScreen(state: state, names: names));

    await tester.enterText(find.byType(TextField), '000000');
    await tester.pumpAndSettle();

    expect(find.textContaining('No customer matches'), findsOneWidget);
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

    await tester.longPress(find.text('1 sale · avg \$5.00'));
    await tester.pumpAndSettle();

    // A small dialog, not the full customer sheet.
    expect(find.text('Customer name'), findsOneWidget);
    // The summary card says "NET SALES"; the sheet's own totals use other
    // labels, so the absence of the sheet is checked by its buttons.
    expect(find.text('Call'), findsNothing);

    await tester.enterText(find.byType(TextField).last, 'Hodan');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Hodan'), findsWidgets);
  });

  testWidgets('customer tile opens the detail sheet with Call and Rename', (tester) async {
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
          transactionId: 'D1',
        ),
        Sale(
          messageId: 'r',
          amount: 5,
          occurredAt: now.add(const Duration(minutes: 5)),
          customer: '',
          transactionId: 'D1',
          reversed: true,
        ),
      ];
    final names = CustomerNames(userId: 'test-user');
    addTearDown(names.dispose);
    await pumpScreen(tester, CustomersScreen(state: state, names: names));

    // The first ranking row, scrolled into view by moving the page itself.
    // The sale and its reversal net to zero, so the row reads avg $0.00.
    await tester.tap(find.text('1 sale · avg \$0.00').hitTestable());
    await tester.pumpAndSettle();

    // Both primary actions are obvious buttons.
    expect(find.text('Call'), findsOneWidget);
    expect(find.text('Add name'), findsOneWidget);
    // Both the page summary and the sheet show a NET SALES figure.
    expect(find.text('NET SALES'), findsWidgets);
    expect(find.text('REVERSALS'), findsOneWidget);
    expect(find.text('Transactions'), findsOneWidget);
    // The reversed row is labelled in words, not just marked with a colour.
    expect(find.textContaining('Reversed - money given back'), findsOneWidget);

    // Every list numbers its rows, New and Long Gone included.
    expect(find.text('Nº 1'), findsWidgets);
  });

  testWidgets('customers list is virtualised and pages by 40', (tester) async {
    final now = DateTime.now();
    final state = AppState()
      ..loading = false
      ..vouchers = const []
      ..sales = [
        for (var i = 0; i < 60; i++)
          Sale(
            messageId: 'p$i',
            amount: 1,
            occurredAt: now,
            customer: '71700${i.toString().padLeft(4, '0')}',
            transactionId: 'P$i',
          ),
      ];
    final names = CustomerNames(userId: 'test-user');
    addTearDown(names.dispose);
    await pumpScreen(tester, CustomersScreen(state: state, names: names));

    // The first page is 40 of the 60 customers; the button sits under the rows.
    final more = find.textContaining('Show 20 more');
    for (var i = 0; i < 30 && more.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
    }
    expect(more, findsOneWidget);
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











