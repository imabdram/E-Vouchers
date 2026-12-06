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

  Future<void> _loadLocal() async {
    if (userId.isEmpty) return;
    VoucherStore.instance.setUser(userId);
    vouchers = await VoucherStore.instance.all();
    sales = await VoucherStore.instance.allSales();
  }

  // ---------------------------------------------------------------------------
  // derived numbers
  // ---------------------------------------------------------------------------

  DateTime get now => DateTime.now();

  MonthReport get thisMonth =>
      buildMonthReport(vouchers, now.year, now.month);

  List<Voucher> get todayVouchers => vouchersOnDay(vouchers, now);

  double get todayTotal =>
      todayVouchers.fold<double>(0, (sum, v) => sum + v.amount);

  int get todayCount => todayVouchers.length;

  double get allTimeTotal => vouchers.fold<double>(0, (sum, v) => sum + v.amount);

  int get allTimeCount => vouchers.length;

  List<Voucher> vouchersOn(DateTime day) => vouchersOnDay(vouchers, day);

  MonthReport reportFor(int year, int month) =>
      buildMonthReport(vouchers, year, month);

  /// Customers are built from the sale messages, corrected by reversals.
  CustomerReport customerReportFor(
    int year,
    int month, {
    Map<String, String> names = const {},
  }) =>
      buildCustomerReport(sales, year, month, names: names, now: now);

  /// Every sale of one customer, newest first, with reversals marked.
  List<CustomerEntry> historyFor(String number) => customerHistory(sales, number);

  double get todaySalesTotal => sales
      .where((s) => !s.reversed && sameDay(s.occurredAt, now))
      .fold<double>(0, (sum, s) => sum + s.amount);

  int get todaySalesCount =>
      sales.where((s) => !s.reversed && sameDay(s.occurredAt, now)).length;

  /// Reloads the local list after a statement import.
  Future<void> reloadLocal() async {
    await _loadLocal();
    notifyListeners();
  }

  bool get hasData => vouchers.isNotEmpty;

  double get todaySales => sales
      .where((s) => sameDay(s.occurredAt, now))
      .fold<double>(0, (sum, s) => sum + s.amount);

  double get monthSales => sales
      .where((s) => s.occurredAt.year == now.year && s.occurredAt.month == now.month)
      .fold<double>(0, (sum, s) => sum + s.amount);
}
