// E-vouchers read from the operator's "913" SMS messages.
//
// The message format is fixed:
//
//   You received Airtime from 252710000040 - mfsuser on 22/11/2026 18:46:41,
//   TransactionID is 04343000000029593460; Amount is $+6.00.
//   And you received commission $+0.00. Now your balance is $+6.15.
//
// Only "Amount is $+..." is summed. The commission line and the balance line are
// deliberately ignored: adding either would inflate the total.
//
// The sender inside the message ("from 252710000040 - mfsuser") is kept
// internally for matching and server sync, but the app displays every received
// e-voucher as "You".
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';
import 'package:sqflite/sqflite.dart';

import 'db_schema.dart';

/// The payer the voucher messages are usually about. Used as a fallback when a
/// message mentions the payer but its "from ..." part cannot be read.
const String payerMsisdn = '252710000040';

/// Message fragments used to find sales and reversals in the inbox whatever
/// shortcode they arrive from.
const String sourceTransactionMarker = 'Reversal of transaction';
const String sellMarker = 'airtime to';

/// Formats an amount the way the vouchers are written: $245.00, $1,240.50.
String money(double value) {
  final negative = value < 0;
  final fixed = value.abs().toStringAsFixed(2);
  final dot = fixed.indexOf('.');
  final whole = fixed.substring(0, dot);
  final decimals = fixed.substring(dot + 1);

  final grouped = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) grouped.write(',');
    grouped.write(whole[i]);
  }
  return '${negative ? '-' : ''}\$$grouped.$decimals';
}

/// "1 visit" / "3 visits".

/// One airtime voucher, parsed out of a single SMS.
class Voucher {
  final String messageId;
  final double amount;
  final DateTime receivedAt;

  /// The customer's number as written in the message, e.g. 252710000040.
  final String customer;

  /// The customer's label as written in the message, e.g. "mfsuser".
  final String customerName;

  /// Operator transaction ID from the SMS, used for server-side de-duplication.
  final String transactionId;

  /// Where the row came from: `sms` or `statement` (imported .xls).
  final String source;

  const Voucher({
    required this.messageId,
    required this.amount,
    required this.receivedAt,
    this.customer = '',
    this.customerName = '',
    this.transactionId = '',
    this.source = 'sms',
  });

  /// The app no longer shows customer identities. Every received e-voucher is
  /// displayed as "You"; the raw sender stays in [customer]/[customerName] for
  /// matching and server sync.
  String get displaySender => 'You';

  bool get isImported => source == 'statement' || messageId.startsWith('statement:');

  String get sourceLabel => isImported ? 'IMPORTED' : 'SMS';


  Voucher copyWith({
    double? amount,
    DateTime? receivedAt,
    String? customer,
    String? customerName,
    String? transactionId,
    String? source,
  }) =>
      Voucher(
        messageId: messageId,
        amount: amount ?? this.amount,
        receivedAt: receivedAt ?? this.receivedAt,
        customer: customer ?? this.customer,
        customerName: customerName ?? this.customerName,
        transactionId: transactionId ?? this.transactionId,
        source: source ?? this.source,
      );
}

/// Parses one 913 message. Returns null when the text is not a voucher message,
/// so unrelated messages from the same sender are skipped rather than counted.
Voucher? parseVoucherMessage(String body, {String messageId = ''}) {
  // Only inbound airtime counts. The inbox query also matches messages that just
  // mention the payer, and an outgoing transfer must not inflate the total.
  final lower = body.toLowerCase();
  if (!lower.contains('you received')) return null;
  if (lower.contains('failed') || lower.contains('not successful')) return null;

  final date = RegExp(
    r'on\s+(\d{1,2})/(\d{1,2})/(\d{4})\s+(\d{1,2}):(\d{2}):(\d{2})',
  ).firstMatch(body);
  final amount = RegExp(
    r'Amount\s+is\s+\$([+-]?[0-9]+(?:\.[0-9]+)?)',
    caseSensitive: false,
  ).firstMatch(body);

  if (date == null || amount == null) return null;

  final day = int.parse(date.group(1)!);
  final month = int.parse(date.group(2)!);
  final year = int.parse(date.group(3)!);
  final hour = int.parse(date.group(4)!);
  final minute = int.parse(date.group(5)!);
  final second = int.parse(date.group(6)!);

  final value = double.tryParse(amount.group(1)!);
  if (value == null) return null;

  // "from 252710000040 - mfsuser on ..." - both parts are optional so an
  // unfamiliar but otherwise valid voucher still counts, under the payer.
  final from = RegExp(
    r'from\s+([0-9]{6,15})\s*(?:-\s*([^,\n]{1,50}?))?\s+on\s',
    caseSensitive: false,
  ).firstMatch(body);

  var customer = from?.group(1) ?? '';
  var customerName = _cleanName(from?.group(2) ?? '');
  if (customer.isEmpty && body.contains(payerMsisdn)) {
    customer = payerMsisdn;
  }

  final txn = RegExp(
    r'TransactionID\s+is\s+([0-9A-Za-z]+)',
    caseSensitive: false,
  ).firstMatch(body);

  return Voucher(
    messageId: messageId,
    amount: value,
    // The timestamp inside the message is local time on the handset.
    receivedAt: DateTime(year, month, day, hour, minute, second),
    customer: customer,
    customerName: customerName,
    transactionId: txn?.group(1) ?? '',
  );
}

String _cleanName(String raw) =>
    raw.replaceAll(RegExp(r'\s+'), ' ').trim().replaceAll(RegExp(r'[.,;:]+$'), '').trim();

/// Local cache of parsed vouchers, keyed by the SMS id so re-reading the inbox
/// can never double-count a message.
///
/// Re-reading updates the stored row as well: that is how a phone upgrading
/// from an older build backfills the customer of messages it already had.
class VoucherStore {
  VoucherStore._();
  static final VoucherStore instance = VoucherStore._();

  Database? _db;
  String? _userId;

  void setUser(String? userId) {
    _userId = userId;
  }

  String get _owner {
    final id = _userId;
    if (id == null || id.isEmpty) {
      throw StateError('No signed-in user.');
    }
    return id;
  }

  Future<Database> get db async {
    if (_db != null) return _db!;
    final dir = await getDatabasesPath();
    _db = await openDatabase(
      p.join(dir, 'evouchers.db'),
      version: kDatabaseVersion,
      onCreate: (database, _) => createSchema(database),
      onUpgrade: (database, from, _) => migrateSchema(database, from),
      onOpen: ensureColumns,
    );
    return _db!;
  }

  /// First sign-in on an upgraded phone claims vouchers that predate accounts,
  /// and marks them for upload to the new server.
  Future<void> claimLegacy(String userId) async {
    final database = await db;
    await database.update(
      'vouchers',
      {'user_id': userId, 'synced': 0},
      where: "user_id is null or user_id = ''",
    );
    await database.update(
      'sales',
      {'user_id': userId, 'synced': 0},
      where: "user_id is null or user_id = ''",
    );
  }

  /// Upserts a batch. Existing rows are refreshed with the newest parse.
  ///
  /// A voucher is identified by its operator transaction reference as well as
  /// the SMS id: that is what stops an imported statement row and its SMS from
  /// both being counted.
  Future<void> saveAll(
    Iterable<Voucher> vouchers, {
    String? userId,
    String source = 'sms',
  }) async {
    final list = vouchers.toList();
    if (list.isEmpty) return;
    final owner = userId ?? _owner;
    final database = await db;

    final existing = await database.query(
      'vouchers',
      columns: ['message_id', 'transaction_ref'],
      where: 'user_id = ?',
      whereArgs: [owner],
    );
    final refToMessage = <String, String>{};
    for (final row in existing) {
      final ref = (row['transaction_ref'] ?? '') as String;
      if (ref.isNotEmpty) refToMessage[ref] = (row['message_id'] ?? '') as String;
    }

    final batch = database.batch();
    for (final v in list) {
      if (isDuplicateTransaction(v, refToMessage)) {
        // The same receipt already exists under another local row.
        continue;
      }
      batch.rawInsert(
        '''insert into vouchers
             (message_id, amount, received_at, customer, customer_name,
              user_id, transaction_ref, synced, source)
           values (?, ?, ?, ?, ?, ?, ?, 0, ?)
           on conflict(message_id) do update set
             amount = excluded.amount,
             received_at = excluded.received_at,
             customer = excluded.customer,
             customer_name = excluded.customer_name,
             transaction_ref = excluded.transaction_ref,
             source = excluded.source,
             user_id = coalesce(nullif(vouchers.user_id, ''), excluded.user_id)''',
        [
          v.messageId,
          v.amount,
          v.receivedAt.toIso8601String(),
          v.customer,
          v.customerName,
          owner,
          v.transactionId,
          source,
        ],
      );
      if (v.transactionId.isNotEmpty) {
        refToMessage[v.transactionId] = v.messageId;
      }
    }
    await batch.commit(noResult: true);
  }

  /// Every voucher for the signed-in user, newest first.
  Future<List<Voucher>> all({String? userId}) async {
    final owner = userId ?? _owner;
    final rows = await (await db).query(
      'vouchers',
      where: 'user_id = ?',
      whereArgs: [owner],
      orderBy: 'received_at desc',
    );
    return rows.map(_fromRow).toList();
  }

  Future<int> count({String? userId}) async {
    final owner = userId ?? _owner;
    final r = await (await db).rawQuery(
      'select count(*) as n from vouchers where user_id = ?',
      [owner],
    );
    return (r.first['n'] as int?) ?? 0;
  }

  Future<List<Voucher>> unsynced({String? userId, int limit = 200}) async {
    final owner = userId ?? _owner;
    final rows = await (await db).query(
      'vouchers',
      where: 'user_id = ? and synced = 0',
      whereArgs: [owner],
      orderBy: 'received_at asc',
      limit: limit,
    );
    return rows.map(_fromRow).toList();
  }

  Future<void> markSynced(Iterable<String> messageIds) async {
    final ids = messageIds.toList();
    if (ids.isEmpty) return;
    final database = await db;
    final batch = database.batch();
    for (final id in ids) {
      batch.update('vouchers', {'synced': 1}, where: 'message_id = ?', whereArgs: [id]);
    }
    await batch.commit(noResult: true);
  }

  /// A transaction pulled from the server, already known to the backend.
  Future<void> insertServerVoucher(Voucher voucher, {String source = 'sms'}) async {
    await (await db).insert(
      'vouchers',
      {
        'message_id': voucher.messageId,
        'amount': voucher.amount,
        'received_at': voucher.receivedAt.toIso8601String(),
        'customer': voucher.customer,
        'customer_name': voucher.customerName,
        'user_id': _owner,
        'transaction_ref': voucher.transactionId,
        'synced': 1,
        'source': source,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  // --------------------------------------------------------------- sales
  Future<void> saveSales(Iterable<Sale> sales, {String? userId}) async {
    final list = sales.toList();
    if (list.isEmpty) return;
    final owner = userId ?? _owner;
    final database = await db;
    final batch = database.batch();
    for (final s in list) {
      batch.rawInsert(
        '''insert into sales
             (message_id, user_id, amount, occurred_at, customer,
              transaction_ref, reversed, synced)
           values (?, ?, ?, ?, ?, ?, ?, 0)
           on conflict(message_id) do update set
             amount = excluded.amount,
             occurred_at = excluded.occurred_at,
             customer = excluded.customer,
             transaction_ref = excluded.transaction_ref,
             reversed = excluded.reversed,
             user_id = coalesce(nullif(sales.user_id, ''), excluded.user_id)''',
        [
          s.messageId,
          owner,
          s.amount,
          s.occurredAt.toIso8601String(),
          s.customer,
          s.transactionId,
          s.reversed ? 1 : 0,
        ],
      );
    }
    await batch.commit(noResult: true);
    _salesCache = null;
  }

  /// Last read of the sales table, so the Customers tab does not hit SQLite on
  /// every rebuild. Cleared whenever sales are written.
  List<Sale>? _salesCache;
  String? _salesCacheOwner;

  Future<List<Sale>> allSales({String? userId, bool fresh = false}) async {
    final owner = userId ?? _owner;
    if (!fresh && _salesCache != null && _salesCacheOwner == owner) {
      return _salesCache!;
    }
    final rows = await (await db).query(
      'sales',
      where: 'user_id = ?',
      whereArgs: [owner],
      orderBy: 'occurred_at desc',
    );
    final result = rows.map(_saleFromRow).toList();
    _salesCache = result;
    _salesCacheOwner = owner;
    return result;
  }

  Future<List<Sale>> unsyncedSales({String? userId, int limit = 200}) async {
    final owner = userId ?? _owner;
    final rows = await (await db).query(
      'sales',
      where: 'user_id = ? and synced = 0',
      whereArgs: [owner],
      orderBy: 'occurred_at asc',
      limit: limit,
    );
    return rows.map(_saleFromRow).toList();
  }

  Future<void> markSalesSynced(Iterable<String> messageIds) async {
    final ids = messageIds.toList();
    if (ids.isEmpty) return;
    final database = await db;
    final batch = database.batch();
    for (final id in ids) {
      batch.update('sales', {'synced': 1}, where: 'message_id = ?', whereArgs: [id]);
    }
    await batch.commit(noResult: true);
  }

  Future<void> insertServerSale(Sale sale) async {
    await (await db).insert(
      'sales',
      {
        'message_id': sale.messageId,
        'user_id': _owner,
        'amount': sale.amount,
        'occurred_at': sale.occurredAt.toIso8601String(),
        'customer': sale.customer,
        'synced': 1,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }
}

/// True when this receipt already exists locally under a different SMS id.
/// Used so an imported statement row and its SMS never both count.
bool isDuplicateTransaction(Voucher voucher, Map<String, String> refToMessage) {
  if (voucher.transactionId.isEmpty) return false;
  final other = refToMessage[voucher.transactionId];
  return other != null && other != voucher.messageId;
}

Voucher _fromRow(Map<String, Object?> r) => Voucher(      messageId: (r['message_id'] ?? '') as String,
      amount: (r['amount'] as num?)?.toDouble() ?? 0,
      receivedAt:
          DateTime.tryParse((r['received_at'] ?? '') as String) ?? DateTime.now(),
      customer: (r['customer'] ?? '') as String,
      customerName: (r['customer_name'] ?? '') as String,
      transactionId: (r['transaction_ref'] ?? '') as String,
      source: (r['source'] ?? 'sms') as String,
    );

Sale _saleFromRow(Map<String, Object?> r) => Sale(
      messageId: (r['message_id'] ?? '') as String,
      amount: (r['amount'] as num?)?.toDouble() ?? 0,
      occurredAt:
          DateTime.tryParse((r['occurred_at'] ?? '') as String) ?? DateTime.now(),
      customer: (r['customer'] ?? '') as String,
      transactionId: (r['transaction_ref'] ?? '') as String,
      reversed: ((r['reversed'] as int?) ?? 0) == 1,
    );

/// One airtime sale sent from the phone.
class Sale {
  final String messageId;
  final double amount;
  final DateTime occurredAt;
  final String customer;

  /// The operator's TransactionID ("TransactionID is 0435..."). A reversal
  /// message names this id, which is how a sale and its reversal are paired.
  final String transactionId;

  /// True when this row is a reversal that credits a sale back.
  final bool reversed;

  const Sale({
    required this.messageId,
    required this.amount,
    required this.occurredAt,
    this.customer = '',
    this.transactionId = '',
    this.reversed = false,
  });

  /// Sales messages carry only the buyer's number.
  String get customerKey => customer.isEmpty ? 'unknown' : customer;

  String get customerLabel =>
      customer.isEmpty ? 'Unknown customer' : customer;

  bool get isReversal => reversed;

  /// +amount for a sale, -amount for a reversal.
  double get signedAmount => reversed ? -amount : amount;
}

/// Parses: "You sell $+0.50 of airtime to 717964546 on 29-11-2026 at 11:14:41
/// New EVC balance is $+3.85."
Sale? parseSaleMessage(String body, {String messageId = ''}) {
  if (parseReversalMessage(body) != null) return null;

  final lower = body.toLowerCase();
  if (!lower.contains('you sell') && !lower.contains('you sold')) return null;
  if (lower.contains('failed') || lower.contains('not successful')) return null;

  final amount = RegExp(
    r'You\s+(?:sell|sold)\s+\$\s*\+?([0-9]+(?:\.[0-9]+)?)\s+of\s+airtime',
    caseSensitive: false,
  ).firstMatch(body);
  final date = RegExp(
    r'on\s+(\d{1,2})-(\d{1,2})-(\d{4})\s+at\s+(\d{1,2}):(\d{2}):(\d{2})',
    caseSensitive: false,
  ).firstMatch(body);
  final customer = RegExp(
    r'airtime\s+to\s+([0-9]{6,15})',
    caseSensitive: false,
  ).firstMatch(body);
  final txn = RegExp(
    r'TransactionID\s+is\s+([0-9A-Za-z]+)',
    caseSensitive: false,
  ).firstMatch(body);

  if (amount == null || date == null) return null;
  final value = double.tryParse(amount.group(1)!);
  if (value == null) return null;

  return Sale(
    messageId: messageId,
    amount: value,
    occurredAt: DateTime(
      int.parse(date.group(3)!),
      int.parse(date.group(2)!),
      int.parse(date.group(1)!),
      int.parse(date.group(4)!),
      int.parse(date.group(5)!),
      int.parse(date.group(6)!),
    ),
    customer: customer?.group(1) ?? '',
    // Older sale messages put the id in front ("0435... confirmed.") and the
    // newer ones after "TransactionID is".
    transactionId: txn?.group(1) ?? _leadingTransactionId(body),
  );
}

/// Reads a receipt number that starts the message, as in
/// "04357400000030142714 confirmed. You sell ...".
String _leadingTransactionId(String body) {
  final match = RegExp(r'^\s*([0-9]{12,24})\b').firstMatch(body);
  return match?.group(1) ?? '';
}

/// Parses a reversal:
///
///   Reversal of transaction 04357400000030142714 has been successfully
///   reversed on 06/12/2026 at 09:19:05, TransactionID is
///   04357500000030145565, and $+0.50 is credited to your CPS account.
///
/// [originalId] is the id of the sale being reversed; it is what lets the app
/// subtract this amount from that sale and from the customer who bought it.
class Reversal {
  final String messageId;
  final String originalId;
  final String transactionId;
  final double amount;
  final DateTime occurredAt;

  const Reversal({
    required this.messageId,
    required this.originalId,
    required this.transactionId,
    required this.amount,
    required this.occurredAt,
  });
}

Reversal? parseReversalMessage(String body, {String messageId = ''}) {
  final lower = body.toLowerCase();
  if (!lower.contains('reversal of transaction')) return null;
  if (!lower.contains('has been') || !lower.contains('reversed')) return null;

  final original = RegExp(
    r'Reversal\s+of\s+transaction\s+([0-9A-Za-z]+)',
    caseSensitive: false,
  ).firstMatch(body);
  final txn = RegExp(
    r'TransactionID\s+is\s+([0-9A-Za-z]+)',
    caseSensitive: false,
  ).firstMatch(body);
  final amount = RegExp(
    r'\$\s*\+?([0-9]+(?:\.[0-9]+)?)\s+is\s+credited',
    caseSensitive: false,
  ).firstMatch(body) ??
      RegExp(r'\$\s*\+?([0-9]+(?:\.[0-9]+)?)', caseSensitive: false)
          .firstMatch(body);
  final date = RegExp(
    r'on\s+(\d{1,2})/(\d{1,2})/(\d{4})\s+at\s+(\d{1,2}):(\d{2}):(\d{2})',
    caseSensitive: false,
  ).firstMatch(body);

  if (original == null || amount == null || date == null) return null;
  final value = double.tryParse(amount.group(1)!);
  if (value == null) return null;

  return Reversal(
    messageId: messageId,
    originalId: original.group(1)!,
    transactionId: txn?.group(1) ?? '',
    amount: value,
    occurredAt: DateTime(
      int.parse(date.group(3)!),
      int.parse(date.group(2)!),
      int.parse(date.group(1)!),
      int.parse(date.group(4)!),
      int.parse(date.group(5)!),
      int.parse(date.group(6)!),
    ),
  );
}

// =============================================================================
// totals and reports
// =============================================================================

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

List<Voucher> vouchersInMonth(Iterable<Voucher> all, int year, int month) =>
    all.where((v) => v.receivedAt.year == year && v.receivedAt.month == month).toList();

List<Voucher> vouchersOnDay(Iterable<Voucher> all, DateTime day) =>
    all.where((v) => sameDay(v.receivedAt, day)).toList();

// =============================================================================
// customers (from sale messages, corrected by reversals)
// =============================================================================

/// One buyer's activity: sales, reversals and the net amount.
///
/// A reversal subtracts from the customer who bought the original sale, even
/// when the reversal arrives in a later month.
class CustomerStat {
  final String number;

  /// Sales that were not reversed.
  final int count;

  /// Net amount: sales minus reversed sales.
  final double total;

  /// How many of this customer's sales were reversed.
  final int reversedCount;

  /// Amount credited back by reversals.
  final double reversedTotal;

  final DateTime lastAt;
  final DateTime? lastReversalAt;

  /// Given on the phone (or imported from a statement); shown instead of the
  /// number. Never synced.
  final String name;

  const CustomerStat({
    required this.number,
    required this.count,
    required this.total,
    required this.lastAt,
    this.reversedCount = 0,
    this.reversedTotal = 0,
    this.lastReversalAt,
    this.name = '',
  });

  CustomerStat withName(String value) => CustomerStat(
        number: number,
        count: count,
        total: total,
        lastAt: lastAt,
        reversedCount: reversedCount,
        reversedTotal: reversedTotal,
        lastReversalAt: lastReversalAt,
        name: value,
      );

  /// Gross sales before reversals.
  double get gross => total + reversedTotal;

  /// The name if the user gave one, otherwise the number.
  String get label => name.isNotEmpty ? name : (number.isEmpty ? 'Unknown customer' : number);

  bool get hasName => name.isNotEmpty;

  double get average => count == 0 ? 0 : total / count;

  String get key => number.isEmpty ? 'unknown' : number;
}

/// True when [number] or [name] matches what the user typed.
///
/// Numbers are compared on digits only and with a leading 0 ignored, so
/// "0717102026", "717102026" and "252717102026" all find the same customer.
bool customerMatches(String query, {required String number, required String name}) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;

  if (name.toLowerCase().contains(q)) return true;

  final typed = q.replaceAll(RegExp(r'[^0-9]'), '');
  if (typed.isEmpty) return false;

  final digits = number.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return false;

  // The national 0 is decorative: compare the significant digits.
  final needle = _withoutNationalZero(typed);

  // A full local number (9 digits) matches its tail, so 0717..., 717... and
  // the 252-prefixed form all find the same customer.
  if (needle.length >= 9) {
    final tail = needle.substring(needle.length - 9);
    return digits.endsWith(tail);
  }
  // Anything shorter must start the number. A plain "contains" let 00000 match
  // any number ending in zeros, which turned "no such customer" into a hit.
  return _withoutNationalZero(digits).startsWith(needle);
}

/// A leading national 0 is cosmetic: nobody searches for it deliberately.
String _withoutNationalZero(String digits) =>
    digits.length > 1 && digits.startsWith('0') ? digits.substring(1) : digits;

/// Everything one month of the Customers tab needs.
class CustomerReport {
  final int year;
  final int month;

  /// Net sales for the month (sales minus reversals credited in this month).
  final double total;
  final int count;
  final int customers;

  /// Reversals received this month: amount and number.
  final double reversalTotal;
  final int reversalCount;

  /// Today's figures, inside the selected month. Zero when the selected month
  /// is not the current one.
  final double todayTotal;
  final int todayCount;
  final double todayReversalTotal;
  final int todayReversalCount;

  /// Highest net amount first.
  final List<CustomerStat> byAmount;

  /// Most sales first.
  final List<CustomerStat> byFrequency;

  /// The names the report was built with. Used as the cache key: an empty map
  /// and a map with entries can never share a cached report.
  final Map<String, String> names;

  /// Customers whose first purchase ever is in this month and was made today.
  final int newToday;

  /// Customers with exactly one sale this month and no sales in the 90 days
  /// before it: genuine newcomers of the month.
  final List<CustomerStat> boughtOnce;

  /// Customers with at least two sales in the 90 days before their single sale
  /// this month, who never bought again after it.
  final List<CustomerStat> longGone;

  const CustomerReport({
    required this.year,
    required this.month,
    required this.total,
    required this.count,
    required this.customers,
    required this.reversalTotal,
    required this.reversalCount,
    required this.byAmount,
    required this.byFrequency,
    this.todayTotal = 0,
    this.todayCount = 0,
    this.todayReversalTotal = 0,
    this.todayReversalCount = 0,
    this.newToday = 0,
    this.boughtOnce = const [],
    this.longGone = const [],
    this.names = const {},
  });

  double get average => count == 0 ? 0 : total / count;

  CustomerStat? get topPayer => byAmount.isEmpty ? null : byAmount.first;

  CustomerStat? get topFrequent => byFrequency.isEmpty ? null : byFrequency.first;

  static CustomerReport empty(int year, int month) => CustomerReport(
        year: year,
        month: month,
        total: 0,
        count: 0,
        customers: 0,
        reversalTotal: 0,
        reversalCount: 0,
        byAmount: const [],
        byFrequency: const [],
      );
}

/// Pairs every sale with the reversal that references its TransactionID.
///
/// Returns the sales of [year]/[month] with their net values, plus the
/// reversals received inside that month. A reversal always belongs to the
/// customer of the original sale, so percentages stay attributable even when
/// the credit lands in a later month.
CustomerReport buildCustomerReport(
  Iterable<Sale> all,
  int year,
  int month, {
  Map<String, String> names = const {},
  DateTime? now,
}) {
  final sales = <Sale>[];
  final reversalBySaleId = <String, List<Sale>>{};

  // Pair first, over every month, so a reversal reaches its original sale.
  for (final sale in all) {
    if (sale.reversed) {
      final id = sale.transactionId;
      if (id.isEmpty) continue;
      reversalBySaleId.putIfAbsent(id, () => []).add(sale);
    }
  }

  for (final sale in all) {
    if (!sale.reversed && sale.occurredAt.year == year && sale.occurredAt.month == month) {
      sales.add(sale);
    }
  }

  bool inMonth(DateTime at) => at.year == year && at.month == month;

  final today = now ?? DateTime.now();
  bool isToday(DateTime at) =>
      at.year == today.year && at.month == today.month && at.day == today.day;

  // Reversals credited this month, whatever sale they belong to; the ones from
  // today are counted again for the "today" figures.
  var reversalTotal = 0.0;
  var reversalCount = 0;
  var todayReversalTotal = 0.0;
  var todayReversalCount = 0;
  for (final list in reversalBySaleId.values) {
    for (final reversal in list) {
      if (!inMonth(reversal.occurredAt)) continue;
      reversalTotal += reversal.amount;
      reversalCount += 1;
      if (isToday(reversal.occurredAt)) {
        todayReversalTotal += reversal.amount;
        todayReversalCount += 1;
      }
    }
  }

  // Today's sales, net of their reversals.
  var todayTotal = 0.0;
  var todayCount = 0;
  for (final sale in sales) {
    if (!isToday(sale.occurredAt)) continue;
    todayTotal += sale.amount;
    todayCount += 1;
    for (final reversal in reversalBySaleId[sale.transactionId] ?? const <Sale>[]) {
      todayTotal -= reversal.amount;
    }
  }

  if (sales.isEmpty) {
    return CustomerReport(
      year: year,
      month: month,
      total: 0,
      count: 0,
      customers: 0,
      reversalTotal: reversalTotal,
      reversalCount: reversalCount,
      todayTotal: todayTotal,
      todayCount: todayCount,
      todayReversalTotal: todayReversalTotal,
      todayReversalCount: todayReversalCount,
      byAmount: const [],
      byFrequency: const [],
    );
  }

  var netTotal = 0.0;
  final grouped = <String, List<Sale>>{};
  for (final sale in sales) {
    grouped.putIfAbsent(sale.customerKey, () => []).add(sale);
  }

  final stats = <CustomerStat>[];
  grouped.forEach((key, list) {
    var gross = 0.0;
    var reversed = 0.0;
    var reversedCount = 0;
    DateTime? lastReversal;
    var last = list.first.occurredAt;
    for (final sale in list) {
      gross += sale.amount;
      if (sale.occurredAt.isAfter(last)) last = sale.occurredAt;
      for (final reversal in reversalBySaleId[sale.transactionId] ?? const <Sale>[]) {
        reversed += reversal.amount;
        reversedCount += 1;
        if (lastReversal == null || reversal.occurredAt.isAfter(lastReversal)) {
          lastReversal = reversal.occurredAt;
        }
      }
    }
    final net = gross - reversed;
    netTotal += net;
    final number = key == 'unknown' ? '' : key;
    stats.add(CustomerStat(
      number: number,
      count: list.length,
      total: net,
      lastAt: last,
      reversedCount: reversedCount,
      reversedTotal: reversed,
      lastReversalAt: lastReversal,
      name: names[number] ?? '',
    ));
  });

  final byAmount = [...stats]..sort((a, b) => b.total.compareTo(a.total));
  final byFrequency = [...stats]
    ..sort((a, b) {
      final byCount = b.count.compareTo(a.count);
      return byCount != 0 ? byCount : b.total.compareTo(a.total);
    });

  // --- bought once / long gone -------------------------------------------
  //
  // Both lists look at the 90 days before each customer's single sale this
  // month. A customer with more than one sale this month is a regular buyer and
  // appears in neither list.
  const lookback = Duration(days: 90);
  final boughtOnce = <CustomerStat>[];
  final longGone = <CustomerStat>[];
  var newToday = 0;

  for (final stat in stats) {
    if (stat.count != 1) continue;

    final before = all.where((sale) =>
        !sale.reversed &&
        sale.customerKey == stat.key &&
        sale.occurredAt.isBefore(stat.lastAt) &&
        sale.occurredAt.isAfter(stat.lastAt.subtract(lookback)));

    final earlier = before.length;
    final after = all.any((sale) =>
        !sale.reversed &&
        sale.customerKey == stat.key &&
        sale.occurredAt.isAfter(stat.lastAt));

    // A sale that was reversed is not a purchase, so it never makes a customer
    // a newcomer or a long-gone regular.
    final reversed = stat.reversedCount > 0;

    if (earlier == 0) {
      if (!reversed) {
        boughtOnce.add(stat);
      }
    } else if (earlier >= 2 && !after && !reversed) {
      longGone.add(stat);
    }
  }

  boughtOnce.sort((a, b) => a.lastAt.compareTo(b.lastAt));
  longGone.sort((a, b) => a.lastAt.compareTo(b.lastAt));

  // "New today" is the number of newcomers today, repeated buyers included:
  // it answers "how many new people did I win today", while [boughtOnce] only
  // ever holds customers with one visit, so the two can differ by design.
  for (final stat in stats) {
    // A sale that was reversed did not happen, so it is neither a visit nor a
    // new customer.
    if (stat.reversedCount > 0 && stat.count == 1) continue;
    if (!isToday(stat.lastAt)) continue;
    final earlier = all.any((sale) =>
        !sale.reversed &&
        sale.customerKey == stat.key &&
        sale.occurredAt.isBefore(stat.lastAt) &&
        sale.occurredAt.isAfter(stat.lastAt.subtract(lookback)));
    if (!earlier) newToday += 1;
  }

  return CustomerReport(
    year: year,
    month: month,
    total: netTotal,
    count: sales.length,
    customers: stats.length,
    reversalTotal: reversalTotal,
    reversalCount: reversalCount,
    todayTotal: todayTotal,
    todayCount: todayCount,
    todayReversalTotal: todayReversalTotal,
    todayReversalCount: todayReversalCount,
    newToday: newToday,
    names: names,
    byAmount: byAmount,
    byFrequency: byFrequency,
    boughtOnce: boughtOnce,
    longGone: longGone,
  );
}

// =============================================================================
// airtime sales totals (net of reversals)
// =============================================================================

/// One day's or one month's airtime sales, already netted against reversals.
///
/// The distinction the app must never blur: **E-vouchers** are money received
/// into the seller's EVC wallet, while **sales** are airtime sold out to
/// customers. A reversal gives money back to the seller, so it is subtracted
/// from the sale it cancels - but only from the period that sold it, so a month
/// never reports a sale it did not make.
class SalesTotals {
  /// Net amount: sales minus the part reversed.
  final double net;

  /// Sales made in the period (each counted once).
  final int count;

  /// Reversals received in the period, whatever period the sale was made.
  final double reversalTotal;
  final int reversalCount;

  const SalesTotals({
    this.net = 0,
    this.count = 0,
    this.reversalTotal = 0,
    this.reversalCount = 0,
  });

  static const empty = SalesTotals();

  bool get isEmpty => count == 0 && reversalCount == 0;

  /// Gross sales before reversals.
  double get gross => net + reversalTotal;

  /// The part of [reversalTotal] that cancels sales of this period.
  double get nettingReversals => gross - net;

  SalesTotals operator +(SalesTotals other) => SalesTotals(
        net: net + other.net,
        count: count + other.count,
        reversalTotal: reversalTotal + other.reversalTotal,
        reversalCount: reversalCount + other.reversalCount,
      );
}

/// Sales made on [day], net of the reversals that cancel them.
SalesTotals buildDaySales(Iterable<Sale> all, DateTime day) {
  final sales = <Sale>[];
  final reversalTotalByOriginal = <String, double>{};
  final reversalBySaleId = <String, List<Sale>>{};

  for (final sale in all) {
    if (sale.reversed) {
      if (sale.transactionId.isNotEmpty) {
        reversalBySaleId.putIfAbsent(sale.transactionId, () => []).add(sale);
      }
    } else if (sameDay(sale.occurredAt, day)) {
      sales.add(sale);
    }
  }

  var net = 0.0;
  var reversalTotal = 0.0;
  var reversalCount = 0;

  for (final sale in sales) {
    net += sale.amount;
    for (final reversal in reversalBySaleId[sale.transactionId] ?? const <Sale>[]) {
      net -= reversal.amount;
      reversalTotalByOriginal[reversal.transactionId] =
          (reversalTotalByOriginal[reversal.transactionId] ?? 0) + reversal.amount;
    }
  }

  // Every reversal received on the day, whether or not its sale is in view.
  for (final list in reversalBySaleId.values) {
    for (final reversal in list) {
      if (sameDay(reversal.occurredAt, day)) {
        reversalTotal += reversal.amount;
        reversalCount += 1;
      }
    }
  }

  return SalesTotals(
    net: net,
    count: sales.length,
    reversalTotal: reversalTotal,
    reversalCount: reversalCount,
  );
}

/// Sales made in [year]/[month], net of the reversals that cancel them.
SalesTotals buildMonthSales(Iterable<Sale> all, int year, int month) {
  bool inMonth(DateTime at) => at.year == year && at.month == month;

  final sales = <Sale>[];
  final reversalBySaleId = <String, List<Sale>>{};

  for (final sale in all) {
    if (sale.reversed) {
      if (sale.transactionId.isNotEmpty) {
        reversalBySaleId.putIfAbsent(sale.transactionId, () => []).add(sale);
      }
    } else if (inMonth(sale.occurredAt)) {
      sales.add(sale);
    }
  }

  var net = 0.0;
  for (final sale in sales) {
    net += sale.amount;
    for (final reversal in reversalBySaleId[sale.transactionId] ?? const <Sale>[]) {
      net -= reversal.amount;
    }
  }

  var reversalTotal = 0.0;
  var reversalCount = 0;
  for (final list in reversalBySaleId.values) {
    for (final reversal in list) {
      if (inMonth(reversal.occurredAt)) {
        reversalTotal += reversal.amount;
        reversalCount += 1;
      }
    }
  }

  return SalesTotals(
    net: net,
    count: sales.length,
    reversalTotal: reversalTotal,
    reversalCount: reversalCount,
  );
}

/// Every transaction of one customer, newest first, with reversals marked.
List<CustomerEntry> customerHistory(Iterable<Sale> all, String number) {
  final sales = all.where((s) =>
      !s.reversed && s.customerKey == (number.isEmpty ? 'unknown' : number)).toList();
  final salesById = {
    for (final sale in sales)
      if (sale.transactionId.isNotEmpty) sale.transactionId: sale,
  };
  final reversalsByOriginal = <String, List<Sale>>{};
  for (final sale in all) {
    if (!sale.reversed) continue;
    if (salesById.containsKey(sale.transactionId)) {
      reversalsByOriginal.putIfAbsent(sale.transactionId, () => []).add(sale);
    }
  }

  final entries = <CustomerEntry>[];
  for (final sale in sales) {
    final reversals = reversalsByOriginal[sale.transactionId] ?? const <Sale>[];
    entries.add(CustomerEntry(
      sale: sale,
      reversalAmount: reversals.fold<double>(0, (sum, r) => sum + r.amount),
      reversalCount: reversals.length,
    ));
  }
  entries.sort((a, b) => b.sale.occurredAt.compareTo(a.sale.occurredAt));
  return entries;
}

class CustomerEntry {
  final Sale sale;
  final double reversalAmount;
  final int reversalCount;

  const CustomerEntry({
    required this.sale,
    required this.reversalAmount,
    required this.reversalCount,
  });

  double get net => sale.amount - reversalAmount;

  bool get isReversed => reversalCount > 0;
}


/// Totals for one calendar month, chart-ready.
class MonthReport {
  final int year;
  final int month;
  final double total;
  final int count;
  final Map<int, double> byDay;
  final Map<int, int> byDayCount;

  /// Who the vouchers came from, biggest sender first.
  final List<SenderStat> senders;

  const MonthReport({
    required this.year,
    required this.month,
    required this.total,
    required this.count,
    required this.byDay,
    required this.byDayCount,
    this.senders = const [],
  });

  int get days => daysInMonth(year, month);

  double get averagePerDay => total / days;

  double get averagePerVoucher => count == 0 ? 0 : total / count;

  static MonthReport empty(int year, int month) => MonthReport(
        year: year,
        month: month,
        total: 0,
        count: 0,
        byDay: const {},
        byDayCount: const {},
      );
}

MonthReport buildMonthReport(Iterable<Voucher> all, int year, int month) {
  final vouchers = vouchersInMonth(all, year, month);
  var total = 0.0;
  final byDay = <int, double>{};
  final byDayCount = <int, int>{};

  for (final v in vouchers) {
    total += v.amount;
    byDay[v.receivedAt.day] = (byDay[v.receivedAt.day] ?? 0) + v.amount;
    byDayCount[v.receivedAt.day] = (byDayCount[v.receivedAt.day] ?? 0) + 1;
  }

  return MonthReport(
    year: year,
    month: month,
    total: total,
    count: vouchers.length,
    byDay: byDay,
    byDayCount: byDayCount,
    senders: buildSenderStats(vouchers),
  );
}

/// One sender's contributions in a period: how much they sent and how often.
class SenderStat {
  final String number;
  final String name;
  final int count;
  final double total;
  final DateTime lastAt;

  const SenderStat({
    required this.number,
    required this.name,
    required this.count,
    required this.total,
    required this.lastAt,
  });

  /// Sender labels are lowercase handles such as "mfsuser" or "hodan.ali".
  /// Shown capitalised at the start of a name: "Mfsuser".
  String get label {
    if (name.isNotEmpty) {
      return name[0].toUpperCase() + name.substring(1);
    }
    return number.isNotEmpty ? number : 'Unknown sender';
  }

  /// Two letters for the avatar, falling back to the last digits of a number.
  String get initials {
    final words = label.split(RegExp(r'[\s._-]+')).where((w) => w.isNotEmpty).toList();
    if (words.length >= 2) return (words[0][0] + words[1][0]).toUpperCase();
    if (words.length == 1 && words[0].length >= 2 && int.tryParse(words[0]) == null) {
      return words[0].substring(0, 2).toUpperCase();
    }
    final digits = number.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length >= 2) return digits.substring(digits.length - 2);
    return '?';
  }

  String get key => number.isEmpty ? name : number;
}

/// Groups vouchers by the sender written inside the SMS ("from ... - name").
/// Sorted by amount, biggest first.
List<SenderStat> buildSenderStats(Iterable<Voucher> vouchers) {
  final grouped = <String, List<Voucher>>{};
  for (final v in vouchers) {
    final key = v.customer.isNotEmpty
        ? v.customer
        : (v.customerName.isNotEmpty ? v.customerName : 'unknown');
    grouped.putIfAbsent(key, () => []).add(v);
  }

  final stats = <SenderStat>[];
  grouped.forEach((key, list) {
    var total = 0.0;
    var last = list.first.receivedAt;
    for (final v in list) {
      total += v.amount;
      if (v.receivedAt.isAfter(last)) last = v.receivedAt;
    }
    // The newest message wins for the display name.
    final newest = list.reduce((a, b) => b.receivedAt.isAfter(a.receivedAt) ? b : a);
    stats.add(SenderStat(
      number: key == 'unknown' ? '' : newest.customer,
      name: newest.customerName,
      count: list.length,
      total: total,
      lastAt: last,
    ));
  });

  stats.sort((a, b) => b.total.compareTo(a.total));
  return stats;
}

// =============================================================================
// inbox
// =============================================================================

/// What a read of the inbox produced.
///
/// [unrecognised] holds short snippets of messages from the sender that did NOT
/// parse - the fastest way to see why an app total disagrees with the phone.
class SmsSyncResult {
  final int read;
  final int parsed;
  final int sales;
  final List<String> unrecognised;

  const SmsSyncResult({
    required this.read,
    required this.parsed,
    this.sales = 0,
    required this.unrecognised,
  });

  static const empty = SmsSyncResult(read: 0, parsed: 0, sales: 0, unrecognised: []);
}

/// Reads the inbox through the native channel in MainActivity.
class SmsInbox {
  SmsInbox._();
  static final SmsInbox instance = SmsInbox._();

  static const _channel = MethodChannel('icc_record_scanner/sms');

  /// Asks for READ_SMS. Android rates it high-trust, so this is only called when
  /// the user actually opens the E-voucher screen.
  Future<bool> ensurePermission() async {
    final status = await Permission.sms.status;
    if (status.isGranted) return true;
    if (status.isPermanentlyDenied) return false;
    final result = await Permission.sms.request();
    return result.isGranted;
  }

  /// Every message from [senders] OR whose body mentions any of
  /// [bodyContains], newest first. There is deliberately no cap: old vouchers
  /// are as valuable as new ones for the monthly reports.
  ///
  /// Reversal messages can arrive from another sender, so they are matched by
  /// the text "Reversal of transaction" rather than the shortcode.
  Future<List<Map<String, dynamic>>> read({
    List<String> senders = const ['913'],
    List<String>? bodyContains,
  }) async {
    final needles = bodyContains ??
        const [payerMsisdn, sourceTransactionMarker, sellMarker];
    final rows = await _channel.invokeMethod<List<dynamic>>('readVouchers', {
      'senders': senders,
      'bodyContains': needles,
    });
    return (rows ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  /// Reads, parses and caches the whole inbox. Reports how many messages were
  /// read, how many were recognised as vouchers, and a few snippets of the ones
  /// that were not - a zero or a gap here is the quickest way to spot a
  /// permission problem or a message format this parser does not know yet.
  Future<SmsSyncResult> sync({
    required String userId,
    List<String> senders = const ['913'],
    List<String>? bodyContains,
  }) async {
    final messages = await read(senders: senders, bodyContains: bodyContains);
    final vouchers = <Voucher>[];
    final sales = <Sale>[];
    final reversals = <Sale>[];
    final unrecognised = <String>[];

    for (final m in messages) {
      final body = (m['body'] ?? '') as String;
      final id = (m['id'] ?? '').toString();
      final voucher = parseVoucherMessage(body, messageId: id);
      if (voucher != null) {
        vouchers.add(voucher);
        continue;
      }

      final reversal = parseReversalMessage(body, messageId: id);
      if (reversal != null) {
        // Stored as a negative row that points at the sale it credits.
        reversals.add(Sale(
          messageId: id,
          amount: reversal.amount,
          occurredAt: reversal.occurredAt,
          customer: '',
          transactionId: reversal.originalId,
          reversed: true,
        ));
        continue;
      }

      final sale = parseSaleMessage(body, messageId: id);
      if (sale != null) {
        sales.add(sale);
        continue;
      }
      if (unrecognised.length < 5) {
        unrecognised.add(body.length > 160 ? '${body.substring(0, 160)}...' : body);
      }
    }

    await VoucherStore.instance.saveAll(vouchers, userId: userId);
    await VoucherStore.instance.saveSales(sales, userId: userId);
    await VoucherStore.instance.saveSales(reversals, userId: userId);

    return SmsSyncResult(
      read: messages.length,
      parsed: vouchers.length,
      sales: sales.length,
      unrecognised: unrecognised,
    );
  }
}



