import 'package:flutter/material.dart';

import '../../app_theme.dart';
import '../../spacing.dart';
import '../../vouchers.dart';

/// One card for the whole month: what was sold, to how many people, and what
/// came back as reversals.
///
/// Reversals are only called out when there are some - a month with none is not
/// made to look like a problem. The icon and the word "Reversals" carry the
/// meaning, so the red tint is never the only signal.
class CustomerSummaryCard extends StatelessWidget {
  const CustomerSummaryCard({super.key, required this.report});

  final CustomerReport report;

  @override
  Widget build(BuildContext context) {
    final hasReversals = report.reversalCount > 0;
    return Container(
      padding: AppSpace.cardPadding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Metric(
                  label: 'NET SALES',
                  value: money(report.total),
                  caption: 'Today ${money(report.todayTotal)} · '
                      '${report.todayCount} sale${report.todayCount == 1 ? '' : 's'}',
                  color: AppColors.green,
                  semantics:
                      'Net sales this month, ${money(report.total)}. Today ${money(report.todayTotal)}.',
                ),
              ),
              Container(
                width: 1,
                height: 58,
                margin: const EdgeInsets.symmetric(horizontal: AppSpace.card),
                color: AppColors.line,
              ),
              Expanded(
                child: _Metric(
                  label: 'CUSTOMERS',
                  value: '${report.customers}',
                  caption: '${report.newToday} new today',
                  color: AppColors.violet,
                  semantics:
                      'Customers this month, ${report.customers}. ${report.newToday} new today.',
                ),
              ),
            ],
          ),
          if (hasReversals) ...[
            const SizedBox(height: AppSpace.card),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.brandSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.undo_rounded, size: 16, color: AppColors.brand),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Reversals · ${money(report.reversalTotal)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.brandDark,
                      ),
                    ),
                  ),
                  Text(
                    '${report.reversalCount} · today ${money(report.todayReversalTotal)}',
                    style: const TextStyle(fontSize: 12, color: AppColors.brandDark),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.caption,
    required this.color,
    required this.semantics,
  });

  final String label;
  final String value;
  final String caption;
  final Color color;
  final String semantics;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semantics,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              letterSpacing: .8,
              fontWeight: FontWeight.w800,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 24,
                height: 1,
                letterSpacing: -0.6,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            caption,
            maxLines: 2,
            style: const TextStyle(fontSize: 12, height: 1.3, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}
