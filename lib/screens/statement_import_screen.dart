import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../statement_import.dart';
import '../vouchers.dart';
import '../widgets.dart';

class StatementImportScreen extends StatefulWidget {
  const StatementImportScreen({
    super.key,
    required this.plan,
    required this.userId,
  });

  final ImportPlan plan;
  final String userId;

  @override
  State<StatementImportScreen> createState() => _StatementImportScreenState();
}

class _StatementImportScreenState extends State<StatementImportScreen> {
  bool _importing = false;

  Future<void> _import() async {
    if (_importing || widget.plan.missing.isEmpty) return;
    setState(() => _importing = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final count = await importMissingRows(widget.plan, userId: widget.userId);
      if (!mounted) return;
      Navigator.pop(context, count);
    } catch (e) {
      messenger.showSnackBar(SnackBar(
        content: Text('Import failed: ${e.toString().replaceFirst('Exception: ', '')}'),
      ));
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  String get _period {
    final data = widget.plan.statement;
    final start = data.periodStart;
    final end = data.periodEnd;
    if (start == null || end == null) return 'Statement period not in file';
    if (start.year == end.year && start.month == end.month) {
      return '${start.day} – ${end.day} ${monthLabel(end.month)} ${end.year}';
    }
    return '${formatDate(start)} – ${formatDate(end)}';
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final data = plan.statement;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        surfaceTintColor: AppColors.bg,
        title: const Text('Fill missing vouchers',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          Text('Operator statement (.xls)', style: AppText.caption),
          const SizedBox(height: 10),

          // File card
          CardSurface(
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.brandSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.description_outlined,
                      color: AppColors.brand, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data.fileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${data.account.isEmpty ? 'Airtime Account for Agent' : data.account}'
                        '${data.accountHolder.isEmpty ? '' : ' · ${data.accountHolder}'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
                      ),
                      const SizedBox(height: 2),
                      Text(_period,
                          style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
                    ],
                  ),
                ),
                Text(
                    '${data.rows.length} row${data.rows.length == 1 ? '' : 's'}',
                    style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Reconciliation
          CardSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Statement check',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                const Text('Matched by receipt number, not by amount',
                    style: TextStyle(fontSize: 11, color: AppColors.muted)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _CountColumn(
                      value: '${plan.inFile}',
                      caption: 'in file',
                      color: AppColors.ink,
                    ),
                    _CountColumn(
                      value: '${plan.matched}',
                      caption: 'already have',
                      color: AppColors.green,
                    ),
                    _CountColumn(
                      value: '${plan.missing.length}',
                      caption: 'missing',
                      color: AppColors.brand,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          Row(
            children: [
              const Text('Missing from SMS',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              const Spacer(),
              if (plan.missing.isNotEmpty)
                Text(
                  '${plan.missing.length} · ${money(plan.missingTotal)}',
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.brand),
                ),
            ],
          ),
          const SizedBox(height: 8),

          if (plan.missing.isEmpty)
            const CardSurface(
              child: EmptyState(
                icon: Icons.task_alt_rounded,
                title: 'Everything is already on the phone',
                message:
                    'No missing vouchers were found in this statement. Nothing will be added.',
              ),
            )
          else
            for (final row in plan.missing)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.violetSoft,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: const Icon(Icons.download_rounded,
                            size: 16, color: AppColors.violet),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${formatDate(row.completedAt)} · ${formatTime(row.completedAt)}',
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            const Text('Imported voucher',
                                style: TextStyle(
                                    fontSize: 10.5, color: AppColors.muted)),
                          ],
                        ),
                      ),
                      Text(
                        '+${money(row.amount)}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.green,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: plan.missing.isEmpty ? AppColors.muted : AppColors.brand,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            ),
            onPressed: plan.missing.isEmpty || _importing ? null : _import,
            child: _importing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : Text(
                    plan.missing.isEmpty
                        ? 'Nothing to import'
                        : 'Import ${plan.missing.length} voucher${plan.missing.length == 1 ? '' : 's'}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
          ),
          const SizedBox(height: 10),
          if (plan.skippedNonVoucher > 0)
            Text(
              '${plan.skippedNonVoucher} reversal row(s) skipped — not e-voucher receipts.',
              style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
            ),
          const SizedBox(height: 4),
          const Text(
            'Rows already received by SMS are never added again. Imported rows are marked in History.',
            style: TextStyle(fontSize: 10.5, color: AppColors.muted, height: 1.35),
          ),
        ],
      ),
    );
  }
}

class _CountColumn extends StatelessWidget {
  const _CountColumn({
    required this.value,
    required this.caption,
    required this.color,
  });

  final String value;
  final String caption;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 30,
              height: 1,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              color: color,
            ),
          ),
          const SizedBox(height: 5),
          Text(caption,
              style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
        ],
      ),
    );
  }
}
