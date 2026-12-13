// Airtime sales are money sent OUT; e-vouchers are money received. These tests
// pin the netting rule: a reversal cancels the sale it names, and only that
// sale's period is reduced.
import 'package:flutter_test/flutter_test.dart';
import 'package:icc_record_scanner/state.dart';
import 'package:icc_record_scanner/vouchers.dart';

Sale _sale(
  String id,
  double amount,
  DateTime at, {
  String customer = '717000001',
  String txn = '',
  bool reversed = false,
}) =>
    Sale(
      messageId: id,
      amount: amount,
      occurredAt: at,
      customer: customer,
      transactionId: txn.isEmpty ? 'T$id' : txn,
      reversed: reversed,
    );

void main() {
  final day = DateTime(2026, 12, 6, 10);
  final dayBefore = DateTime(2026, 12, 5, 10);
  final november = DateTime(2026, 11, 20, 10);

  group('daily net sales', () {
    test('sums the day and counts the sales', () {
      final all = [
        _sale('a', 5, day),
        _sale('b', 7, day),
        _sale('c', 100, dayBefore),
      ];
      final totals = buildDaySales(all, day);
      expect(totals.net, 12);
      expect(totals.count, 2);
      expect(totals.reversalCount, 0);
    });

    test('a reversal subtracts from the day that sold it', () {
      final all = [
        _sale('a', 5, day, txn: 'X1'),
        _sale('r', 5, day.add(const Duration(hours: 2)), txn: 'X1', reversed: true),
        _sale('b', 10, day),
      ];
      final totals = buildDaySales(all, day);
      // 5 + 10, then the 5 taken back by its reversal.
      expect(totals.net, 10);
      // The reversed sale still counts as a sale that was made.
      expect(totals.count, 2);
      // And the credit received today is reported on its own line.
      expect(totals.reversalTotal, 5);
      expect(totals.reversalCount, 1);
    });

    test('a reversal of yesterday\'s sale does not reduce today', () {
      final all = [
        _sale('a', 5, dayBefore, txn: 'X1'),
        _sale('r', 5, day, txn: 'X1', reversed: true),
      ];
      expect(buildDaySales(all, day).net, 0);
      expect(buildDaySales(all, dayBefore).net, 0);
      // Today received the credit even though it sold nothing.
      expect(buildDaySales(all, day).reversalTotal, 5);
      expect(buildDaySales(all, day).count, 0);
    });

    test('an empty day is empty, not an error', () {
      final totals = buildDaySales(const [], day);
      expect(totals.net, 0);
      expect(totals.isEmpty, isTrue);
    });
  });

  group('monthly net sales', () {
    test('nets the month and keeps the reversal credit visible', () {
      final all = [
        _sale('a', 5, day, txn: 'X1'),
        _sale('b', 10, day),
        _sale('r', 5, day.add(const Duration(hours: 3)), txn: 'X1', reversed: true),
        _sale('c', 99, november),
      ];
      final totals = buildMonthSales(all, 2026, 12);
      expect(totals.net, 10);
      expect(totals.count, 2);
      expect(totals.reversalTotal, 5);
      expect(totals.reversalCount, 1);
    });

    test('a reversal from a later month still cancels its sale', () {
      final all = [
        _sale('a', 5, november, txn: 'X1'),
        _sale('r', 5, DateTime(2026, 12, 1, 9), txn: 'X1', reversed: true),
      ];
      final nov = buildMonthSales(all, 2026, 11);
      expect(nov.net, 0, reason: 'November sold it, November must lose it');
      expect(nov.count, 1);
      expect(nov.reversalTotal, 0, reason: 'the credit arrived in December');

      final dec = buildMonthSales(all, 2026, 12);
      expect(dec.net, 0);
      expect(dec.count, 0);
      expect(dec.reversalTotal, 5);
    });

    test('sales totals never include e-vouchers', () {
      // Only Sale rows are passed here; a voucher is a different type entirely,
      // which is the compile-time guarantee that the two can never mix.
      final all = [_sale('a', 5, day)];
      expect(buildMonthSales(all, 2026, 12).net, 5);
    });
  });

  group('AppState memoisation', () {
    test('a day total is computed once and reused', () {
      final state = AppState()
        ..loading = false
        ..vouchers = const []
        ..sales = [
          _sale('a', 5, day, txn: 'X1'),
          _sale('r', 5, day, txn: 'X1', reversed: true),
          _sale('b', 10, day),
        ];

      final first = state.salesForDay(day);
      expect(first.net, 10);
      // Same cached instance on the next read.
      expect(identical(first, state.salesForDay(day)), isTrue);
    });

    test('a month total is computed once and reused', () {
      final state = AppState()
        ..loading = false
        ..vouchers = const []
        ..sales = [_sale('a', 5, day)];

      final first = state.salesForMonth(2026, 12);
      expect(first.net, 5);
      expect(identical(first, state.salesForMonth(2026, 12)), isTrue);
      // A different month is a different cache entry.
      expect(state.salesForMonth(2026, 11).net, 0);
    });

    test('today figures follow the clock', () {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 9);
      final state = AppState()
        ..loading = false
        ..vouchers = const []
        ..sales = [
          _sale('a', 3, today),
          _sale('b', 4, today.subtract(const Duration(days: 1))),
        ];

      expect(state.todaySalesFigures.net, 3);
      expect(state.todaySalesFigures.count, 1);
      expect(state.todaySalesTotal, 3);
      expect(state.todaySalesCount, 1);
    });
  });
}
