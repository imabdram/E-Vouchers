import 'dart:async';

import 'package:flutter/foundation.dart';

import 'api.dart';
import 'sync_service.dart';
import 'vouchers.dart';

/// One source of truth for the signed-in user: their vouchers and sales.
class AppState extends ChangeNotifier {
  AppState({
    this.userId = '',
    ApiClient? api,
    SyncService? syncService,
    this.offline = false,
  }) : _syncService = syncService ?? SyncService(api: api ?? ApiClient());

  final String userId;
  final SyncService _syncService;

  /// Offline edition: no session, no API, no push/pull. Everything is local.
  final bool offline;

  List<Voucher> vouchers = const [];
  List<Sale> sales = const [];
  bool loading = true;
  bool syncing = false;
  bool denied = false;
  String? error;
  String? syncError;
  SmsSyncResult lastSync = SmsSyncResult.empty;
  DateTime? checkedAt;

  bool _refreshing = false;

  Future<void> refresh({bool requestPermission = true}) async {
    if (_refreshing) return;
    _refreshing = true;
    loading = true;
    error = null;
    notifyListeners();

    try {
      if (userId.isNotEmpty) {
        VoucherStore.instance.setUser(userId);
        await VoucherStore.instance.claimLegacy(userId);
      }

      if (requestPermission) {
        final granted = await SmsInbox.instance.ensurePermission();
        if (!granted) {
          denied = true;
          await _loadLocal();
          return;
        }
      }

      denied = false;
      final result = await SmsInbox.instance.sync(userId: userId);
      lastSync = result;
      await _loadLocal();
      checkedAt = DateTime.now();
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
    } finally {
      loading = false;
      _refreshing = false;
      notifyListeners();
    }

    if (userId.isNotEmpty && !denied && !offline) {
      await syncNow();
    }
  }

  /// Re-reads the inbox without showing a loading screen.
  Future<void> refreshQuietly() async {
    if (loading || _refreshing) return;
    syncing = true;
    notifyListeners();
    try {
      if (await SmsInbox.instance.ensurePermission()) {
        final result = await SmsInbox.instance.sync(userId: userId);
        lastSync = result;
        denied = false;
        checkedAt = DateTime.now();
        await _loadLocal();
      } else {
        denied = true;
      }
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
    } finally {
      syncing = false;
      notifyListeners();
    }
    if (userId.isNotEmpty && !denied && !offline) await syncNow();
  }

  /// Push local records, then pull this user's server history.
  Future<void> syncNow() async {
    if (offline || userId.isEmpty || syncing) return;
    syncing = true;
    syncError = null;
    notifyListeners();
    try {
      final outcome = await _syncService.syncNow(userId);
      if (!outcome.ok) syncError = outcome.error;
      await _loadLocal();
      checkedAt = DateTime.now();
    } catch (e) {
      syncError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  /// Replaces the in-memory lists and drops every cached derived number.
  ///
  /// Everything that scans the whole history (month reports, customer
  /// rankings) is computed from these two lists, so they are only ever set
  /// here — never assigned directly, which is what keeps the caches honest.
  void _setData(List<Voucher> newVouchers, List<Sale> newSales) {
    vouchers = newVouchers;
    sales = newSales;
    _dataRevision += 1;
    _vouchersByMonth.clear();
    _vouchersByDay.clear();
    _customerReports.clear();
    _monthTotals.clear();
    _salesByDay.clear();
    _salesByMonth.clear();
  }

  Future<void> _loadLocal() async {
    if (userId.isEmpty) return;
    VoucherStore.instance.setUser(userId);
    final loadedVouchers = await VoucherStore.instance.all();
    final loadedSales = await VoucherStore.instance.allSales();
    _setData(loadedVouchers, loadedSales);
  }

  // ---------------------------------------------------------------------------
  // derived numbers
  // ---------------------------------------------------------------------------

  DateTime get now => DateTime.now();

  /// Bumped whenever [vouchers] or [sales] change; screens cache against it.
  int get dataRevision => _dataRevision;
  int _dataRevision = 0;

  /// Vouchers of one month, newest first. Built once per month per data load.
  final Map<int, List<Voucher>> _vouchersByMonth = {};

  List<Voucher> vouchersInMonth(int year, int month) {
    final key = year * 12 + month;
    return _vouchersByMonth.putIfAbsent(key, () => [
          for (final v in vouchers)
            if (v.receivedAt.year == year && v.receivedAt.month == month) v,
        ]);
  }

  final Map<int, List<Voucher>> _vouchersByDay = {};

  /// Vouchers of one day, newest first. Cached per data load so the daily tab
  /// and its week strip do not rescan the whole history on every frame.
  List<Voucher> dayVouchers(DateTime day) {
    final key = day.year * 10000 + day.month * 100 + day.day;
    return _vouchersByDay.putIfAbsent(key, () {
      final list = [
        for (final v in vouchers)
          if (sameDay(v.receivedAt, day)) v,
      ]..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
      return list;
    });
  }

  /// "yyyy-mm" → total, for the home chart. One pass, then cached.
  final Map<int, double> _monthTotals = {};

  /// Total received in a month, without building that month's full report.
  double monthTotal(int year, int month) {
    final key = year * 12 + month;
    final cached = _monthTotals[key];
    if (cached != null) return cached;
    var sum = 0.0;
    for (final v in vouchers) {
      if (v.receivedAt.year == year && v.receivedAt.month == month) sum += v.amount;
    }
    _monthTotals[key] = sum;
    return sum;
  }

  // ------------------------------------------------------- airtime sales
  //
  // Sales are money sent OUT to customers, net of reversals - not the
  // e-vouchers received. Home, Daily and Monthly show these next to the
  // voucher figures, so the two are memoised separately.

  final Map<int, SalesTotals> _salesByDay = {};
  final Map<int, SalesTotals> _salesByMonth = {};

  /// Net sales on [day], memoised per data load.
  SalesTotals salesForDay(DateTime day) {
    final key = day.year * 10000 + day.month * 100 + day.day;
    return _salesByDay.putIfAbsent(key, () => buildDaySales(sales, day));
  }

  /// Net sales in [year]/[month], memoised per data load.
  SalesTotals salesForMonth(int year, int month) {
    final key = year * 12 + month;
    return _salesByMonth.putIfAbsent(
        key, () => buildMonthSales(sales, year, month));
  }

  /// Today's net sales: what the dashboard labels "Sales today".
  SalesTotals get todaySalesFigures => salesForDay(now);

  final Map<int, CustomerReport> _customerReports = {};

  /// Cached per month, invalidated whenever the data or the names change.
  /// Accounts for tens of thousands of rows must not be rebuilt on every frame.
  CustomerReport customerReportFor(
    int year,
    int month, {
    Map<String, String> names = const {},
  }) {
    final key = year * 12 + month;
    final cached = _customerReports[key];
    if (cached != null && cached.names.length == names.length) return cached;
    final report = buildCustomerReport(sales, year, month, names: names, now: now);
    _customerReports[key] = report;
    return report;
  }

  MonthReport get thisMonth => reportFor(now.year, now.month);

  List<Voucher> get todayVouchers => vouchersOnDay(vouchers, now);

  double get todayTotal =>
      todayVouchers.fold<double>(0, (sum, v) => sum + v.amount);

  int get todayCount => todayVouchers.length;

  double get allTimeTotal => vouchers.fold<double>(0, (sum, v) => sum + v.amount);

  int get allTimeCount => vouchers.length;

  List<Voucher> vouchersOn(DateTime day) => vouchersOnDay(vouchers, day);

  MonthReport reportFor(int year, int month) =>
      buildMonthReport(vouchersInMonth(year, month), year, month);

  /// Every sale of one customer, newest first, with reversals marked.
  List<CustomerEntry> historyFor(String number) => customerHistory(sales, number);

  /// Sales that were not reversed, newest first. Scans once per data load.
  late List<Sale> _liveSales = <Sale>[];

  List<Sale> get liveSales {
    if (_liveSalesRevision != _dataRevision) {
      _liveSales = [for (final s in sales) if (!s.reversed) s];
      _liveSalesRevision = _dataRevision;
    }
    return _liveSales;
  }

  int _liveSalesRevision = -1;

  double get todaySalesTotal {
    final today = now;
    var sum = 0.0;
    for (final s in liveSales) {
      if (sameDay(s.occurredAt, today)) sum += s.amount;
    }
    return sum;
  }

  int get todaySalesCount {
    final today = now;
    return liveSales.where((s) => sameDay(s.occurredAt, today)).length;
  }

  /// Reloads the local list after a statement import.
  Future<void> reloadLocal() async {
    await _loadLocal();
    notifyListeners();
  }

  bool get hasData => vouchers.isNotEmpty;

  double get todaySales {
    final today = now;
    return liveSales
        .where((s) => sameDay(s.occurredAt, today))
        .fold<double>(0, (sum, s) => sum + s.amount);
  }

  double get monthSales {
    final today = now;
    return liveSales
        .where((s) =>
            s.occurredAt.year == today.year && s.occurredAt.month == today.month)
        .fold<double>(0, (sum, s) => sum + s.amount);
  }
}
