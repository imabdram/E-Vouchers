// The 913 message parser, sale parser and month totals.
import 'package:flutter_test/flutter_test.dart';
import 'package:icc_record_scanner/vouchers.dart';

const sample1 =
    'You received Airtime from 252710000040 - mfsuser on 22/11/2026 18:46:41, '
    'TransactionID is 04343000000029593460; Amount is \$+6.00. And you received '
    'commission \$+0.00. Now your balance is \$+6.15.';

const sample2 =
    'You received Airtime from 252710000040 - mfsuser on 22/11/2026 19:34:54, '
    'TransactionID is 04343200000029596192; Amount is \$+10.00. And you received '
    'commission \$+0.00. Now your balance is \$+14.15.';

const otherCustomer =
    'You received Airtime from 252611111111 - hodan.ali on 03/11/2026 09:05:00, '
    'TransactionID is 1; Amount is \$+5.00. And you received commission \$+0.00.';

void main() {
  group('parseVoucherMessage', () {
    test('reads amount, timestamp, internal sender and transaction id', () {
      final v = parseVoucherMessage(sample1, messageId: '1')!;
      expect(v.amount, 6.00);
      expect(v.receivedAt, DateTime(2026, 11, 22, 18, 46, 41));
      expect(v.messageId, '1');
      expect(v.customer, '252710000040');
      expect(v.customerName, 'mfsuser');
      expect(v.transactionId, '04343000000029593460');
      expect(v.source, 'sms');
    });

    test('shows every sender as You', () {
      expect(parseVoucherMessage(sample1)!.displaySender, 'You');
      expect(parseVoucherMessage(otherCustomer)!.displaySender, 'You');
    });

    test('sums only Amount, never commission or balance', () {
      final a = parseVoucherMessage(sample1)!;
      final b = parseVoucherMessage(sample2)!;
      expect(a.amount + b.amount, 16.00);
    });

    test('handles whole numbers and larger amounts', () {
      final v = parseVoucherMessage(
        'You received Airtime ... on 01/12/2026 08:00:00, TransactionID is 1; '
        'Amount is \$+25. And you received commission \$+0.00.',
      )!;
      expect(v.amount, 25.0);
      expect(v.customer, '');
    });

    test('falls back to the payer when the text mentions it', () {
      final v = parseVoucherMessage(
        'You received Airtime for $payerMsisdn on 01/12/2026 08:00:00, '
        'Amount is \$+25.',
      )!;
      expect(v.customer, payerMsisdn);
    });

    test('returns null for messages that are not vouchers', () {
      expect(parseVoucherMessage('Your balance is \$+4.00.'), isNull);
      expect(parseVoucherMessage('You received Airtime, no amount here'), isNull);
      expect(parseVoucherMessage(''), isNull);
    });

    test('ignores outgoing transfers that mention the payer', () {
      const outgoing =
          'You sent Airtime to 252710000040 on 22/11/2026 18:46:41, '
          'TransactionID is 1; Amount is \$-5.00. Now your balance is \$+1.00.';
      expect(parseVoucherMessage(outgoing), isNull);
    });
  });

  group('parseSaleMessage', () {
    const sale =
        'You sell \$+0.50 of airtime to 717964546 on 29-11-2026 at 11:14:41 '
        'New EVC balance is \$+3.85.';

    test('reads the amount, time and destination number', () {
      final s = parseSaleMessage(sale, messageId: '77')!;
      expect(s.messageId, '77');
      expect(s.amount, 0.50);
      expect(s.occurredAt, DateTime(2026, 11, 29, 11, 14, 41));
      expect(s.customer, '717964546');
    });

    test('does not treat a voucher as a sale', () {
      expect(parseSaleMessage(sample1), isNull);
      expect(parseVoucherMessage(sale), isNull);
    });
  });

  group('month report', () {    List<Voucher> build() => [
          parseVoucherMessage(sample1, messageId: 'a')!,
          parseVoucherMessage(sample2, messageId: 'b')!,
          parseVoucherMessage(otherCustomer, messageId: 'c')!,
          Voucher(
            messageId: 'e',
            amount: 100,
            receivedAt: DateTime(2026, 10, 31, 23, 59),
            customer: '252710000040',
            customerName: 'mfsuser',
          ),
        ];

    test('total, count and per-day map exclude other months', () {
      final r = buildMonthReport(build(), 2026, 11);
      expect(r.total, 21.0);
      expect(r.count, 3);
      expect(r.byDay[22], 16.0);
      expect(r.byDay[3], 5.0);
      expect(r.byDay.containsKey(31), isFalse);
    });

    test('averages are computed from the received vouchers', () {
      final r = buildMonthReport(build(), 2026, 11);
      expect(r.averagePerVoucher, closeTo(7.0, 0.0001));
      expect(r.averagePerDay, closeTo(21.0 / 30, 0.0001));
    });

    test('an empty month is all zeros', () {
      final r = buildMonthReport(build(), 2026, 9);
      expect(r.total, 0);
      expect(r.count, 0);
      expect(r.averagePerDay, 0);
    });

    test('senders are grouped and sorted by amount', () {
      final r = buildMonthReport(build(), 2026, 11);
      expect(r.senders.length, 2);
      // mfsuser sent 6 + 10, hodan.ali sent 5
      expect(r.senders.first.number, '252710000040');
      expect(r.senders.first.total, 16.0);
      expect(r.senders.first.count, 2);
      expect(r.senders.first.label, 'Mfsuser');
      expect(r.senders.last.number, '252611111111');
      expect(r.senders.last.total, 5.0);
      expect(r.senders.last.label, 'Hodan.ali');
    });
  });

  group('imported voucher', () {
    test('is marked as imported and still displays You', () {
      final v = Voucher(
        messageId: 'statement:04350500000029853915',
        amount: 6,
        receivedAt: DateTime(2026, 11, 29, 7, 50),
        customer: '252710000040',
        customerName: 'mfsuser',
        transactionId: '04350500000029853915',
        source: 'statement',
      );
      expect(v.isImported, isTrue);
      expect(v.sourceLabel, 'IMPORTED');
      expect(v.displaySender, 'You');
    });

    test('the same receipt is never stored under two SMS ids', () {
      const refs = {'R1': 'statement:R1'};
      final sms = Voucher(
        messageId: '12345',
        amount: 6,
        receivedAt: DateTime(2026, 11, 29, 7, 50),
        transactionId: 'R1',
      );
      final same = sms.copyWith(); // message id unchanged
      expect(isDuplicateTransaction(sms, refs), isTrue);
      expect(isDuplicateTransaction(same, {'R1': '12345'}), isFalse);
      expect(
        isDuplicateTransaction(sms.copyWith(transactionId: 'R2'), refs),
        isFalse,
      );
    });
  });

  group('customer report', () {
    Sale sale(String id, double amount, int day, String number) => Sale(
          messageId: id,
          amount: amount,
          occurredAt: DateTime(2026, 11, day, 10, 0),
          customer: number,
        );

    final sales = [
      sale('1', 5.0, 2, '717000001'),
      sale('2', 9.0, 3, '717000001'),
      sale('3', 50.0, 4, '717000002'),
      sale('4', 1.0, 5, '717000003'),
      sale('5', 2.0, 6, '717000003'),
      sale('6', 3.0, 7, '717000003'),
      // October: must be excluded from November
      sale('7', 100.0, 1, '717000002'),
    ];

    test('totals and customer count are for the chosen month only', () {
      final report = buildCustomerReport(
        sales.where((s) => s.messageId != '7'),
        2026,
        11,
      );
      expect(report.total, 70.0); // 5 + 9 + 50 + 1 + 2 + 3
      expect(report.count, 6);
      expect(report.customers, 3);
      expect(report.average, closeTo(70 / 6, 0.0001));
    });

    test('most paid orders by amount', () {
      final report = buildCustomerReport(sales, 2026, 11);
      expect(report.byAmount.first.number, '717000002');
      expect(report.byAmount.first.total, 150.0); // 50 this month + the October sale
      expect(report.topPayer!.number, '717000002');
    });

    test('most frequent orders by number of sales', () {
      final report = buildCustomerReport(sales, 2026, 11);
      expect(report.byFrequency.first.number, '717000003');
      expect(report.byFrequency.first.count, 3);
      expect(report.topFrequent!.count, 3);
    });

    test('an empty month has no customers', () {
      final report = buildCustomerReport(sales, 2026, 9);
      expect(report.customers, 0);
      expect(report.byAmount, isEmpty);
      expect(report.byFrequency, isEmpty);
      expect(report.topPayer, isNull);
    });
  });

  group('reversals', () {
    const saleText =
        '04357400000030142714 confirmed. You sell \$+0.50 of airtime to '
        '717108790 on 06-12-2026 at 08:15:02 New EVC balance is \$+5.95.';
    const reversalText =
        'Reversal of transaction 04357400000030142714 has been successfully '
        'reversed on 06/12/2026 at 09:19:05, TransactionID is '
        '04357500000030145565, and \$+0.50 is credited to your CPS account. '
        'New CPS account balance is \$+4.95.';

    test('a sale keeps its TransactionID', () {
      final sale = parseSaleMessage(saleText, messageId: 's1')!;
      expect(sale.transactionId, '04357400000030142714');
      expect(sale.amount, 0.50);
      expect(sale.customer, '717108790');
      expect(sale.reversed, isFalse);
    });

    test('a reversal names the sale it cancels', () {
      final reversal = parseReversalMessage(reversalText, messageId: 'r1')!;
      expect(reversal.originalId, '04357400000030142714');
      expect(reversal.transactionId, '04357500000030145565');
      expect(reversal.amount, 0.50);
      expect(reversal.occurredAt, DateTime(2026, 12, 6, 9, 19, 5));
    });

    test('a reversal is never parsed as a sale', () {
      expect(parseSaleMessage(reversalText), isNull);
    });

    test('the reversal subtracts from the customer and the month', () {
      final sale = parseSaleMessage(saleText, messageId: 's1')!;
      final other = Sale(
        messageId: 's2',
        amount: 10,
        occurredAt: DateTime(2026, 12, 5, 10),
        customer: '717000002',
        transactionId: 'R2',
      );
      final reversal = Sale(
        messageId: 'r1',
        amount: 0.50,
        occurredAt: DateTime(2026, 12, 6, 9, 19, 5),
        transactionId: '04357400000030142714',
        reversed: true,
      );

      final report = buildCustomerReport([sale, other, reversal], 2026, 12);
      // 10 + a 0.50 sale that was reversed (whole receipt) = 10.00
      expect(report.total, closeTo(10.00, 0.001));
      expect(report.reversalTotal, closeTo(0.50, 0.001));
      expect(report.reversalCount, 1);

      final buyer = report.byAmount.firstWhere((c) => c.number == '717108790');
      expect(buyer.total, closeTo(0.0, 0.001));
      expect(buyer.reversedCount, 1);
      expect(buyer.reversedTotal, closeTo(0.50, 0.001));
    });

    test('a reversal in a later month still subtracts from that month', () {
      final sale = Sale(
        messageId: 's1',
        amount: 3,
        occurredAt: DateTime(2026, 11, 30, 10),
        customer: '717000009',
        transactionId: 'T1',
      );
      final reversal = Sale(
        messageId: 'r1',
        amount: 3,
        occurredAt: DateTime(2026, 12, 1, 9),
        transactionId: 'T1',
        reversed: true,
      );
      // December receives the credit, so the month that holds the sale drops
      // to zero and December reports the reversal on its own line.
      final november = buildCustomerReport([sale, reversal], 2026, 11);
      expect(november.total, closeTo(0.0, 0.001));
      expect(november.reversalTotal, 0);
      final december = buildCustomerReport([sale, reversal], 2026, 12);
      expect(december.reversalTotal, closeTo(3.0, 0.001));
      expect(december.reversalCount, 1);
    });

    test('customer history marks reversed transactions', () {      final sale = parseSaleMessage(saleText, messageId: 's1')!;
      final reversal = Sale(
        messageId: 'r1',
        amount: 0.50,
        occurredAt: DateTime(2026, 12, 6, 9, 19, 5),
        transactionId: '04357400000030142714',
        reversed: true,
      );
      final history = customerHistory([sale, reversal], '717108790');
      expect(history.length, 1);
      expect(history.first.isReversed, isTrue);
      expect(history.first.net, closeTo(0.0, 0.001));
    });
  });

  group('customers: today and one-time', () {
    final now = DateTime(2026, 12, 6, 18, 0);

    Sale s(String id, double amount, DateTime at, {String? customer, bool rev = false, String txn = ''}) =>
        Sale(
          messageId: id,
          amount: amount,
          occurredAt: at,
          customer: rev ? '' : (customer ?? ''),
          transactionId: txn,
          reversed: rev,
        );

    final sales = [
      // Today: 5 and 10, one of them reversed today
      s('a', 5, DateTime(2026, 12, 6, 9), customer: '717000001', txn: 'X1'),
      s('b', 10, DateTime(2026, 12, 6, 10), customer: '717000002', txn: 'X2'),
      s('c', 5, DateTime(2026, 12, 6, 12), rev: true, txn: 'X1'),
      // Earlier this month, still buying
      s('d', 20, DateTime(2026, 12, 3, 10), customer: '717000002', txn: 'X3'),
      // One-time, old enough to count as long gone ("last week").
      s('e', 7, DateTime(2026, 12, 2, 10), customer: '717000003', txn: 'X4'),
      // One-time, long ago
      s('f', 9, DateTime(2026, 12, 1, 10), customer: '717000004', txn: 'X5'),
    ];

    test('today figures exclude the reversal and count it separately', () {
      final report = buildCustomerReport(sales, 2026, 12, now: now);
      // today: 5 + 10 - 5 reversed
      expect(report.todayTotal, closeTo(10.0, 0.001));
      expect(report.todayCount, 2);
      expect(report.todayReversalTotal, closeTo(5.0, 0.001));
      expect(report.todayReversalCount, 1);
      // month totals include the earlier sale too
      expect(report.reversalCount, 1);
      expect(report.reversalTotal, closeTo(5.0, 0.001));
    });

    test('bought once: first purchase in 90 days, one visit this month', () {
      final report = buildCustomerReport(sales, 2026, 12, now: now);
      // 717000001's only sale was reversed; 717000002 bought twice.
      // Oldest first: 1 Dec (717000004) then 2 Dec (717000003).
      expect(report.boughtOnce.map((c) => c.number).toList(),
          ['717000004', '717000003']);
      expect(report.boughtOnce.every((c) => c.count == 1), isTrue);
      // Nobody's first purchase is today in this set, so nothing is new today.
      expect(report.newToday, 0);
    });

    test('a newcomer who buys today counts as new today', () {
      final report = buildCustomerReport(
        [s('g', 4, DateTime(2026, 12, 6, 9), customer: '717000009', txn: 'X9')],
        2026,
        12,
        now: now,
      );
      expect(report.boughtOnce.map((c) => c.number).toList(), ['717000009']);
      // New today counts first-time buyers, whether or not they bought again.
      expect(report.newToday, 1);
    });

    test('long gone: at least 2 earlier sales in 90 days, never returned', () {
      final history = [
        // Regular buyer: two sales in October, then one in December, no more.
        s('h1', 3, DateTime(2026, 10, 5, 10), customer: '717000010', txn: 'Y1'),
        s('h2', 4, DateTime(2026, 11, 2, 10), customer: '717000010', txn: 'Y2'),
        s('h3', 6, DateTime(2026, 12, 2, 10), customer: '717000010', txn: 'Y3'),
        // Bought once long ago, came back in December: not long gone.
        s('h4', 1, DateTime(2026, 9, 1, 10), customer: '717000011', txn: 'Y4'),
        s('h5', 2, DateTime(2026, 4, 1, 10), customer: '717000011', txn: 'Y5'),
        s('h6', 2, DateTime(2026, 12, 3, 10), customer: '717000011', txn: 'Y6'),
        // Only one sale in the lookback: not long gone either.
        s('h7', 2, DateTime(2026, 10, 20, 10), customer: '717000012', txn: 'Y7'),
        s('h8', 2, DateTime(2026, 12, 4, 10), customer: '717000012', txn: 'Y8'),
      ];
      final report = buildCustomerReport(history, 2026, 12, now: now);
      expect(report.longGone.map((c) => c.number).toList(), ['717000010']);
      expect(report.longGone.first.lastAt, DateTime(2026, 12, 2, 10));
    });

    test('a regular who bought again this month is in neither list', () {
      final report = buildCustomerReport(sales, 2026, 12, now: now);
      final numbers = [
        ...report.boughtOnce.map((c) => c.number),
        ...report.longGone.map((c) => c.number),
      ];
      expect(numbers.contains('717000002'), isFalse);
    });
  });

  group('customer search', () {
    const number = '252717102026';

    test('a leading zero is ignored', () {
      expect(customerMatches('0717102026', number: number, name: ''), isTrue);
      expect(customerMatches('717102026', number: number, name: ''), isTrue);
    });

    test('partial numbers match', () {
      // A short query must start the number; a case-insensitive 252 is the
      // country prefix and is fine.
      expect(customerMatches('252', number: number, name: ''), isTrue);
      expect(customerMatches('710', number: number, name: ''), isFalse);
    });

    test('spaces and dashes are ignored', () {
      expect(customerMatches('0717 102 026', number: number, name: ''), isTrue);
      expect(customerMatches('0717-102026', number: number, name: ''), isTrue);
    });

    test('a name also matches, and an empty query matches everything', () {
      expect(customerMatches('hodan', number: number, name: 'Hodan Ali'), isTrue);
      expect(customerMatches('', number: number, name: ''), isTrue);
      expect(customerMatches('999', number: number, name: 'Hodan'), isFalse);
    });
  });

  group('money', () {
    test('always two decimals and thousands separators', () {
      expect(money(6), '\$6.00');
      expect(money(245.5), '\$245.50');
      expect(money(0), '\$0.00');
      expect(money(1234.5), '\$1,234.50');
      expect(money(1234567.89), '\$1,234,567.89');
    });
  });
}





