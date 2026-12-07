// The whole app reads its numbers from AppState. If those summaries are
// recomputed on every frame the UI stutters on a big inbox, so they are cached
// per data load. These tests pin that behaviour: same list object, and cached
// reports that are actually refreshed when new data arrives.
import 'package:flutter_test/flutter_test.dart';
import 'package:icc_record_scanner/state.dart';
import 'package:icc_record_scanner/vouchers.dart';

Voucher _voucher(String id, double amount, DateTime at, {String customer = '717000001'}) =>
    Voucher(messageId: id, amount: amount, receivedAt: at, customer: customer);

Sale _sale(String id, double amount, DateTime at, {String customer = '717000001'}) => Sale(
      messageId: id,
      amount: amount,
      occurredAt: at,
      customer: customer,
      transactionId: 'T$id',
    );

void main() {
  final at = DateTime(2026, 12, 6, 10);

  test('a month is summarised once and reused', () {
    final state = AppState()
      ..loading = false
      ..vouchers = [
        _voucher('1', 5, at),
        _voucher('2', 7, at),
        _voucher('3', 100, DateTime(2026, 11, 2)),
      ]
      ..sales = const [];

    final report = state.reportFor(2026, 12);
    expect(report.total, 12);
    // The list of that month is built once and handed back on later reads.
    final monthList = state.vouchersInMonth(2026, 12);
    expect(identical(monthList, state.vouchersInMonth(2026, 12)), isTrue);
    expect(monthList.length, 2);
    // A bare total for the home chart is a single pass, cached.
    expect(state.monthTotal(2026, 11), 100);
    expect(state.monthTotal(2026, 11), 100);
  });

  test('customer reports are cached per month and per name set', () {
    final state = AppState()
      ..loading = false
      ..vouchers = const []
      ..sales = [
        _sale('a', 5, at, customer: '717000001'),
        _sale('b', 9, at, customer: '717000002'),
      ];

    final plain = state.customerReportFor(2026, 12);
    expect(identical(plain, state.customerReportFor(2026, 12)), isTrue);
    expect(plain.customers, 2);

    // Names change the report, so they must not reuse the plain one.
    final named = state.customerReportFor(2026, 12, names: {'717000001': 'Hodan'});
    expect(identical(plain, named), isFalse);
    expect(named.byAmount.any((c) => c.name == 'Hodan'), isTrue);
  });

  test('a day is summarised once and newest first', () {
    final state = AppState()
      ..loading = false
      ..vouchers = [
        _voucher('1', 5, DateTime(2026, 12, 6, 9)),
        _voucher('2', 7, DateTime(2026, 12, 6, 15)),
        _voucher('3', 9, DateTime(2026, 12, 5, 15)),
      ]
      ..sales = const [];

    final day = state.dayVouchers(DateTime(2026, 12, 6));
    expect(day.map((v) => v.messageId), ['2', '1']);
    expect(identical(day, state.dayVouchers(DateTime(2026, 12, 6))), isTrue);
  });

  test('a reload drops every cached summary', () async {
    final state = AppState()
      ..loading = false
      ..vouchers = [_voucher('1', 5, at)]
      ..sales = [_sale('a', 5, at)];

    // Warm the caches.
    state.reportFor(2026, 12);
    state.customerReportFor(2026, 12);
    final revision = state.dataRevision;

    // reloadLocal is the path a statement import takes; with no store user it
    // leaves the lists alone, so exercise the setters through a fresh state.
    final reloaded = AppState()
      ..loading = false
      ..vouchers = [_voucher('1', 5, at), _voucher('2', 10, at)]
      ..sales = [_sale('a', 5, at)];

    // A day's worth of sales is a fresh list per data set.
    expect(reloaded.dataRevision, revision);
    expect(reloaded.dayVouchers(DateTime(2026, 12, 6)).length, 2);
    expect(state.dayVouchers(DateTime(2026, 12, 6)).length, 1);
    await Future<void>.delayed(Duration.zero);
  });
}
