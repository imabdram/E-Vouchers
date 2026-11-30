// Imports the operator's "Airtime Account for Agent" statement (.xls/.xlsx) to
// fill vouchers that never reached the phone as an SMS.
//
// The statement has a small header block and then one row per transaction:
//   Receipt No. | Completion Time | ... | Transaction Status | Currency |
//   Paid In | Withdrawn | Balance | Reason Type | Opposite Party | ...
//
// Only completed "Airtime Transfer for Sales-Rep to Any Reseller" rows with a
// positive Paid In are received e-vouchers. "Bundle Purchase Reversal" rows are
// deliberately skipped: they are not e-voucher receipts.
import 'dart:typed_data';

import 'package:excel_plus/excel_plus.dart';

import 'vouchers.dart';

class StatementParseException implements Exception {
  final String message;
  const StatementParseException(this.message);

  @override
  String toString() => message;
}

class StatementRow {
  final String receipt;
  final DateTime completedAt;
  final double amount;
  final String status;
  final String reason;
  final String partyNumber;
  final String partyName;

  const StatementRow({
    required this.receipt,
    required this.completedAt,
    required this.amount,
    required this.status,
    required this.reason,
    required this.partyNumber,
    required this.partyName,
  });

  bool get isVoucherReceipt {
    final okStatus = status.toLowerCase() == 'completed';
    final okReason = reason.toLowerCase().startsWith('airtime transfer');
    return okStatus && okReason && amount > 0;
  }

  bool get isReversal => reason.toLowerCase().contains('reversal');

  String get fingerprint =>
      '${completedAt.toIso8601String()}|${amount.toStringAsFixed(2)}';
}

class StatementData {
  final String fileName;
  final String account;
  final String accountHolder;
  final DateTime? periodStart;
  final DateTime? periodEnd;
  final List<StatementRow> rows;

  const StatementData({
    required this.fileName,
    required this.account,
    required this.accountHolder,
    required this.periodStart,
    required this.periodEnd,
    required this.rows,
  });

  List<StatementRow> get receipts =>
      rows.where((r) => r.isVoucherReceipt).toList();

  double get receiptsTotal =>
      receipts.fold<double>(0, (sum, r) => sum + r.amount);

  int get reversals => rows.where((r) => r.isReversal).length;
}

class ImportPlan {
  final StatementData statement;
  final int matched;
  final int duplicateRows;
  final int skippedNonVoucher;
  final List<StatementRow> missing;

  const ImportPlan({
    required this.statement,
    required this.matched,
    required this.duplicateRows,
    required this.skippedNonVoucher,
    required this.missing,
  });

  int get inFile => statement.receipts.length;

  double get missingTotal =>
      missing.fold<double>(0, (sum, row) => sum + row.amount);
}

/// Reads the first sheet of the workbook. Throws [StatementParseException] when
/// the expected header row is missing, so a wrong file is rejected cleanly.
StatementData parseStatement(Uint8List bytes, {required String fileName}) {
  late final Excel excel;
  try {
    excel = Excel.decodeBytes(bytes);
  } catch (e) {
    throw StatementParseException(
      'That file could not be read as an Excel workbook. Choose the .xls or '
      '.xlsx statement from the operator.',
    );
  }

  if (excel.tables.isEmpty) {
    throw const StatementParseException('The workbook has no sheets.');
  }

  final sheet = excel[excel.tables.keys.first];
  final rows = sheet.rows;

  int headerRow = -1;
  final col = <String, int>{};
  for (var r = 0; r < rows.length; r++) {
    final cells = rows[r];
    final first = _text(cells.isEmpty ? null : cells.first).toLowerCase();
    if (first.contains('receipt no')) {
      headerRow = r;
      for (var c = 0; c < cells.length; c++) {
        col[_text(cells[c]).toLowerCase()] = c;
      }
      break;
    }
  }

  if (headerRow < 0) {
    throw const StatementParseException(
      'This does not look like an operator account statement: '
      'the "Receipt No." header was not found.',
    );
  }

  int? indexOf(List<String> names) {
    for (final name in names) {
      for (final entry in col.entries) {
        if (entry.key.contains(name)) return entry.value;
      }
    }
    return null;
  }

  final receiptCol = indexOf(['receipt no']);
  final timeCol = indexOf(['completion time', 'initiation time']);
  final statusCol = indexOf(['transaction status']);
  final paidCol = indexOf(['paid in']);
  final reasonCol = indexOf(['reason type']);
  final partyCol = indexOf(['opposite party']);

  if (receiptCol == null || timeCol == null || paidCol == null) {
    throw const StatementParseException(
      'The statement is missing one of the required columns: '
      'Receipt No., Completion Time or Paid In.',
    );
  }

  String account = '';
  String holder = '';
  DateTime? periodStart;
  DateTime? periodEnd;

  // Header block, e.g. "Account Holder:" / "Time Period:" rows.
  for (var r = 0; r < headerRow; r++) {
    final cells = rows[r];
    if (cells.length < 2) continue;
    final key = _text(cells[0]).toLowerCase();
    if (key.startsWith('account holder')) {
      holder = _text(cells[1]);
    } else if (key.startsWith('account')) {
      account = _text(cells[1]);
    }
    if (key.startsWith('time period')) {
      for (var c = 1; c < cells.length; c++) {
        final value = _text(cells[c]);
        final parsed = parseStatementDate(value);
        if (parsed != null) {
          periodStart ??= parsed;
          periodEnd = parsed;
        }
      }
    }
  }

  final parsedRows = <StatementRow>[];
  for (var r = headerRow + 1; r < rows.length; r++) {
    final cells = rows[r];
    String at(int? index) =>
        index == null || index >= cells.length ? '' : _text(cells[index]);

    final receipt = at(receiptCol).trim();
    if (receipt.isEmpty) continue;

    final date = parseStatementDate(at(timeCol));
    final amount = parseStatementAmount(at(paidCol));
    if (date == null || amount == null) continue;

    final party = at(partyCol).replaceAll('\t', '').trim();
    var partyNumber = '';
    var partyName = '';
    final dash = party.indexOf('-');
    if (dash >= 0) {
      partyNumber = party.substring(0, dash).trim();
      partyName = party.substring(dash + 1).trim();
    } else {
      partyNumber = party.trim();
    }

    parsedRows.add(StatementRow(
      receipt: receipt,
      completedAt: date,
      amount: amount,
      status: at(statusCol).replaceAll('\t', '').trim(),
      reason: at(reasonCol).replaceAll('\t', '').trim(),
      partyNumber: partyNumber,
      partyName: partyName,
    ));
  }

  return StatementData(
    fileName: fileName,
    account: account,
    accountHolder: holder,
    periodStart: periodStart,
    periodEnd: periodEnd,
    rows: parsedRows,
  );
}

/// Compares the statement with what is already on the phone.
///
/// Receipt number is the primary key. The timestamp+amount fingerprint is a
/// fallback for SMS rows that were saved before the receipt column existed, or
/// whose SMS has since been deleted from the phone.
ImportPlan buildImportPlan(StatementData statement, List<Voucher> existing) {
  final refs = <String>{
    for (final v in existing)
      if (v.transactionId.isNotEmpty) v.transactionId,
  };
  final fingerprints = <String>{
    for (final v in existing)
      '${v.receivedAt.toIso8601String()}|${v.amount.toStringAsFixed(2)}',
  };

  final seen = <String>{};
  var matched = 0;
  var duplicates = 0;
  var skipped = 0;
  final missing = <StatementRow>[];

  for (final row in statement.rows) {
    if (!row.isVoucherReceipt) {
      if (row.isReversal) skipped++;
      continue;
    }
    if (!seen.add(row.receipt)) {
      duplicates++;
      continue;
    }
    if (refs.contains(row.receipt) || fingerprints.contains(row.fingerprint)) {
      matched++;
      continue;
    }
    missing.add(row);
  }

  missing.sort((a, b) => b.completedAt.compareTo(a.completedAt));

  return ImportPlan(
    statement: statement,
    matched: matched,
    duplicateRows: duplicates,
    skippedNonVoucher: skipped,
    missing: missing,
  );
}

Future<int> importMissingRows(ImportPlan plan, {required String userId}) async {
  final vouchers = plan.missing
      .map((row) => Voucher(
            messageId: 'statement:${row.receipt}',
            amount: row.amount,
            receivedAt: row.completedAt,
            customer: row.partyNumber,
            customerName: row.partyName,
            transactionId: row.receipt,
            source: 'statement',
          ))
      .toList();
  await VoucherStore.instance.saveAll(
    vouchers,
    userId: userId,
    source: 'statement',
  );
  return vouchers.length;
}

String _text(dynamic cell) {
  final value = cell?.value;
  if (value == null) return '';
  return value.toString().replaceAll('\t', ' ').trim();
}

DateTime? parseStatementDate(String raw) {
  final value = raw.replaceAll('\t', ' ').trim();
  final match = RegExp(
    r'^(\d{1,2})-(\d{1,2})-(\d{4})\s+(\d{1,2}):(\d{2}):(\d{2})$',
  ).firstMatch(value);
  if (match == null) return null;
  return DateTime(
    int.parse(match.group(3)!),
    int.parse(match.group(2)!),
    int.parse(match.group(1)!),
    int.parse(match.group(4)!),
    int.parse(match.group(5)!),
    int.parse(match.group(6)!),
  );
}

double? parseStatementAmount(String raw) {
  final value = raw.replaceAll(',', '').replaceAll('\$', '').replaceAll('\t', '').trim();
  if (value.isEmpty) return null;
  return double.tryParse(value);
}
