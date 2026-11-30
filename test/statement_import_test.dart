// Statement parsing helpers and the import reconciliation.
//
// The real statement fixture is the operator's legacy .xls export; these tests
// cover both the BIFF reader and the rules for what is missing.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:icc_record_scanner/statement_import.dart';
import 'package:icc_record_scanner/vouchers.dart';

StatementRow row({
  required String receipt,
  required DateTime at,
  required double amount,
  String reason = 'Airtime Transfer for Sales-Rep to Any Reseller',
  String status = 'Completed',
}) =>
    StatementRow(
      receipt: receipt,
      completedAt: at,
      amount: amount,
      status: status,
      reason: reason,
      partyNumber: '252710000040',
      partyName: 'mfsuser',
    );

StatementData data(List<StatementRow> rows) => StatementData(
      fileName: 'statement.xls',
      account: 'Airtime Account for Agent',
      accountHolder: '252717287909',
      periodStart: DateTime(2026, 11, 2),
      periodEnd: DateTime(2026, 11, 29),
      rows: rows,
    );

void main() {
  group('real operator workbook', () {
    test('reads the legacy .xls export', () {
      final bytes = File('test/fixtures/sample_statement.xls').readAsBytesSync();
      final data = parseStatement(Uint8List.fromList(bytes),
          fileName: 'sample_statement.xls');

      expect(data.rows.length, 45);
      expect(data.receipts.length, 42);
      expect(data.receiptsTotal, closeTo(288.45, 0.001));
      expect(data.reversals, 3);
      expect(data.periodStart, DateTime(2026, 11, 1, 8, 43, 24));
      expect(data.periodEnd, DateTime(2026, 11, 29, 8, 48, 23));
      expect(data.receipts.first.receipt, '04350500000029853915');
      expect(data.receipts.first.amount, 6.0);
      expect(data.receipts.first.completedAt, DateTime(2026, 11, 29, 7, 50));
    });
  });

  group('statement dates and amounts', () {    test('parses the operator date format with tabs', () {
      expect(parseStatementDate('\t29-11-2026 07:50:00'),
          DateTime(2026, 11, 29, 7, 50, 0));
      expect(parseStatementDate('bad'), isNull);
    });

    test('parses amounts with currency and commas', () {
      expect(parseStatementAmount('1,234.50'), 1234.50);
      expect(parseStatementAmount('\$6.0'), 6.0);
      expect(parseStatementAmount(''), isNull);
    });
  });

  group('import plan', () {
    final existing = [
      Voucher(
        messageId: 'sms:1',
        amount: 6,
        receivedAt: DateTime(2026, 11, 29, 7, 50),
        transactionId: 'R1',
        source: 'sms',
      ),
      // A legacy row with no transaction id: match on time + amount.
      Voucher(
        messageId: 'sms:2',
        amount: 5,
        receivedAt: DateTime(2026, 11, 28, 17, 56),
        source: 'sms',
      ),
    ];

    final statement = data([
      row(receipt: 'R1', at: DateTime(2026, 11, 29, 7, 50), amount: 6),
      row(receipt: 'R2', at: DateTime(2026, 11, 28, 17, 56), amount: 5),
      row(receipt: 'R3', at: DateTime(2026, 11, 27, 21, 16), amount: 4.5),
      row(
        receipt: 'R4',
        at: DateTime(2026, 11, 27, 6, 19),
        amount: 0.5,
        reason: 'Bundle Purchase Reversal',
      ),
      // Same receipt repeated in one file.
      row(receipt: 'R3', at: DateTime(2026, 11, 27, 21, 16), amount: 4.5),
      // Not completed.
      row(
        receipt: 'R5',
        at: DateTime(2026, 11, 26, 23, 14),
        amount: 7.75,
        status: 'Failed',
      ),
    ]);

    test('matches receipt ids and timestamp fallbacks', () {
      final plan = buildImportPlan(statement, existing);
      expect(plan.inFile, 4); // R1, R2, R3 and the duplicate R3 counted once
      expect(plan.matched, 2);
      expect(plan.missing.length, 1);
      expect(plan.missing.first.receipt, 'R3');
    });

    test('reversals are skipped, not imported', () {
      final plan = buildImportPlan(statement, existing);
      expect(plan.skippedNonVoucher, 1);
      expect(plan.missing.any((r) => r.receipt == 'R4'), isFalse);
    });

    test('a duplicate receipt is counted once', () {
      final plan = buildImportPlan(statement, existing);
      expect(plan.duplicateRows, 1);
    });

    test('an already imported row is matched by transaction id', () {
      final plan = buildImportPlan(statement, [
        ...existing,
        Voucher(
          messageId: 'statement:R3',
          amount: 4.5,
          receivedAt: DateTime(2026, 11, 27, 21, 16),
          transactionId: 'R3',
          source: 'statement',
        ),
      ]);
      expect(plan.missing, isEmpty);
      expect(plan.matched, 3);
    });
  });
}
