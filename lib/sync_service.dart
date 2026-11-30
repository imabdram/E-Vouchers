import 'api.dart';
import 'vouchers.dart';

String externalIdOf(Voucher voucher) {
  if (voucher.messageId.startsWith('sms:') ||
      voucher.messageId.startsWith('statement:')) {
    return voucher.messageId;
  }
  return voucher.source == 'statement'
      ? 'statement:${voucher.messageId}'
      : 'sms:${voucher.messageId}';
}

class SyncOutcome {
  final int pushed;
  final int pulled;
  final String? error;

  const SyncOutcome({this.pushed = 0, this.pulled = 0, this.error});

  bool get ok => error == null;
}

/// Pushes unsynced local SMS records and pulls this user's server history.
/// Everything is keyed by SMS id / receipt number, so retries are idempotent.
class SyncService {
  SyncService({required this.api});

  final ApiClient api;

  Future<SyncOutcome> syncNow(String userId) async {
    try {
      final vouchers = await VoucherStore.instance.unsynced(userId: userId);
      final sales = await VoucherStore.instance.unsyncedSales(userId: userId);

      final payload = <Map<String, dynamic>>[];
      for (final v in vouchers) {
        payload.add({
          'kind': 'evoucher',
          'externalId': externalIdOf(v),
          if (v.transactionId.isNotEmpty) 'transactionRef': v.transactionId,
          'amount': v.amount,
          'occurredAt': v.receivedAt.toUtc().toIso8601String(),
          'customer': v.customer,
          'customerName': v.customerName,
          'source': v.source,
        });
      }
      for (final s in sales) {
        payload.add({
          'kind': 'sale',
          'externalId': 'sms:${s.messageId}',
          'amount': s.amount,
          'occurredAt': s.occurredAt.toUtc().toIso8601String(),
          'customer': s.customer,
          'source': 'sms',
        });
      }

      var pushed = 0;
      if (payload.isNotEmpty) {
        final result = await api.pushTransactions(payload);
        pushed = (result['inserted'] as num?)?.toInt() ?? 0;
        await VoucherStore.instance.markSynced(vouchers.map((v) => v.messageId));
        await VoucherStore.instance.markSalesSynced(sales.map((s) => s.messageId));
      }

      final pulled = await _pull(userId);
      return SyncOutcome(pushed: pushed, pulled: pulled);
    } on ApiException catch (e) {
      return SyncOutcome(error: e.message);
    } catch (e) {
      return SyncOutcome(error: e.toString());
    }
  }

  Future<int> _pull(String userId) async {
    final remote = await api.fetchTransactions();
    final localVouchers = await VoucherStore.instance.all(userId: userId);
    final localSales = await VoucherStore.instance.allSales(userId: userId);

    String keyFor(String id) =>
        id.startsWith('sms:') || id.startsWith('statement:') ? id : 'sms:$id';

    final knownVoucherIds = <String>{
      for (final v in localVouchers) keyFor(v.messageId),
    };
    final knownRefs = <String>{
      for (final v in localVouchers)
        if (v.transactionId.isNotEmpty) v.transactionId,
    };
    final knownSales = <String>{
      for (final s in localSales) keyFor(s.messageId),
    };

    var inserted = 0;
    for (final row in remote) {
      final kind = row['kind'] as String?;
      final externalId = (row['external_id'] ?? '') as String;
      final ref = (row['transaction_ref'] ?? '') as String;
      final amount = (row['amount'] as num?)?.toDouble() ?? 0;
      final occurredAt = DateTime.tryParse((row['occurred_at'] ?? '') as String);
      if (occurredAt == null) continue;

      if (kind == 'evoucher') {
        final key = keyFor(externalId);
        if (knownVoucherIds.contains(key) ||
            (ref.isNotEmpty && knownRefs.contains(ref))) {
          continue;
        }
        final localId = externalId.startsWith('sms:') ? externalId.substring(4) : externalId;
        await VoucherStore.instance.insertServerVoucher(
          Voucher(
            messageId: localId,
            amount: amount,
            receivedAt: occurredAt.toLocal(),
            customer: (row['customer'] ?? '') as String,
            customerName: (row['customer_name'] ?? '') as String,
            transactionId: ref,
          ),
          source: (row['source'] ?? 'sms') as String,
        );
        knownVoucherIds.add(key);
        if (ref.isNotEmpty) knownRefs.add(ref);
        inserted++;
      } else if (kind == 'sale') {
        final key = keyFor(externalId);
        if (knownSales.contains(key)) continue;
        final localId = externalId.startsWith('sms:') ? externalId.substring(4) : externalId;
        await VoucherStore.instance.insertServerSale(
          Sale(
            messageId: localId,
            amount: amount,
            occurredAt: occurredAt.toLocal(),
            customer: (row['customer'] ?? '') as String,
          ),
        );
        knownSales.add(key);
        inserted++;
      }
    }
    return inserted;
  }
}
