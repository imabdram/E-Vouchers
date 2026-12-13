import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../spacing.dart';
import '../report_export.dart';
import '../state.dart';
import '../vouchers.dart';
import '../widgets.dart';

class MonthlyReportScreen extends StatefulWidget {
  const MonthlyReportScreen({super.key, required this.state});

  final AppState state;

  @override
  State<MonthlyReportScreen> createState() => _MonthlyReportScreenState();
}

class _MonthlyReportScreenState extends State<MonthlyReportScreen> {
  late DateTime _month;
  int _selectedDay = 1;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _selectedDay = now.day;
  }

  bool get _isCurrentMonth {
    final now = DateTime.now();
    return _month.year == now.year && _month.month == now.month;
  }

  void _shiftMonth(int delta) {
    final next = DateTime(_month.year, _month.month + delta);
    final now = DateTime.now();
    if (next.isAfter(DateTime(now.year, now.month))) return;
    setState(() {
      _month = next;
      _selectedDay = _isCurrentMonth ? DateTime.now().day : 1;
    });
  }

  Future<void> _export() async {
    setState(() => _exporting = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await shareMonthReport(
        year: _month.year,
        month: _month.month,
        vouchers: widget.state.vouchers,
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(
        content: Text('Could not export: ${e.toString().replaceFirst('Exception: ', '')}'),
      ));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = widget.state.reportFor(_month.year, _month.month);
    final selectedAmount = report.byDay[_selectedDay] ?? 0;
    // Airtime sold this month, net of reversals. Kept on its own line from the
    // e-vouchers so the two kinds of money never look alike.
    final sales = widget.state.salesForMonth(_month.year, _month.month);

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        PageHeader(
          eyebrow: 'Monthly report',
          title: '${monthLabel(_month.month)} ${_month.year}',
          subtitle: 'E-vouchers received this month',
          trailing: Material(
            color: AppColors.ink,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _exporting ? null : _export,
              child: Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                child: _exporting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.ios_share_rounded,
                        size: 20, color: Colors.white),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.card),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
          child: _MonthSwitcher(
            month: _month,
            onPrevious: () => _shiftMonth(-1),
            onNext: _isCurrentMonth ? null : () => _shiftMonth(1),
          ),
        ),
        const SizedBox(height: AppSpace.card),

        // Two labelled groups: money received, then money sold.
        const _GroupLabel(
          icon: Icons.download_rounded,
          text: 'E-vouchers received',
          color: AppColors.green,
        ),
        const SizedBox(height: AppSpace.tight),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
          child: Row(
            children: [
              Expanded(
                child: StatCard(
                  label: 'Total',
                  value: money(report.total),
                  caption: 'this month',
                  icon: Icons.receipt_long_outlined,
                  color: AppColors.green,
                ),
              ),
              const SizedBox(width: AppSpace.tight),
              Expanded(
                child: StatCard(
                  label: 'Vouchers',
                  value: '${report.count}',
                  caption: 'received',
                  icon: Icons.inbox_outlined,
                  color: AppColors.violet,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.tight),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
          child: Row(
            children: [
              Expanded(
                child: StatCard(
                  label: 'Average / day',
                  value: money(report.averagePerDay),
                  caption: 'over ${report.days} days',
                  icon: Icons.calendar_view_month_rounded,
                  color: AppColors.green,
                ),
              ),
              const SizedBox(width: AppSpace.tight),
              Expanded(
                child: StatCard(
                  label: 'Average / voucher',
                  value: money(report.averagePerVoucher),
                  caption: 'per voucher',
                  icon: Icons.stacked_line_chart_rounded,
                  color: AppColors.gold,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.card),

        const _GroupLabel(
          icon: Icons.upload_rounded,
          text: 'Airtime sold to customers',
          color: AppColors.brand,
        ),
        const SizedBox(height: AppSpace.tight),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
          child: Row(
            children: [
              Expanded(
                child: MetricTile(
                  label: 'Total sales',
                  value: money(sales.net),
                  caption: 'net of reversals',
                  icon: Icons.payments_outlined,
                  color: AppColors.brand,
                  semanticsLabel: 'Airtime sales this month, net of reversals, '
                      '${money(sales.net)}',
                ),
              ),
              const SizedBox(width: AppSpace.tight),
              Expanded(
                child: MetricTile(
                  label: 'Sales',
                  value: '${sales.count}',
                  caption: sales.reversalCount > 0
                      ? '${sales.reversalCount} reversed · ${money(sales.reversalTotal)}'
                      : 'no reversals',
                  icon: Icons.storefront_outlined,
                  color: AppColors.gold,
                  semanticsLabel: 'Airtime sales this month, ${sales.count} sales'
                      '${sales.reversalCount > 0 ? ', ${sales.reversalCount} reversed' : ''}',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        SectionHeader(
          title: 'Daily earnings',
          caption: 'Tap a bar to see that day',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
          child: CardSurface(
            padding: const EdgeInsets.fromLTRB(AppSpace.section, 16, 14, 12),
            child: Column(
              children: [
                DailyBarChart(
                  report: report,
                  selectedDay: _selectedDay,
                  onSelect: (day) => setState(() => _selectedDay = day),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.bg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Text(
                        '$_selectedDay ${shortMonth(_month.month)} ${_month.year}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${report.byDayCount[_selectedDay] ?? 0} voucher${(report.byDayCount[_selectedDay] ?? 0) == 1 ? '' : 's'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        money(selectedAmount),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.brand,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),

        SectionHeader(
          title: 'Senders',
          caption: 'Who sent vouchers this month',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
          child: CardSurface(
            padding: EdgeInsets.zero,
            child: report.senders.isEmpty
                ? const EmptyState(
                    icon: Icons.inbox_outlined,
                    title: 'No senders this month',
                    message: 'No vouchers were received in this month.',
                  )
                : Column(
                    children: [
                      for (var i = 0; i < report.senders.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        SenderRow(
                          stat: report.senders[i],
                          monthTotal: report.total,
                        ),
                      ],
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

class _MonthSwitcher extends StatelessWidget {
  const _MonthSwitcher({
    required this.month,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime month;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left_rounded),
            color: AppColors.ink,
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  '${monthLabel(month.month)} ${month.year}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 1),
                const Text('calendar month',
                    style: TextStyle(fontSize: 10.5, color: AppColors.muted)),
              ],
            ),
          ),
          IconButton(
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right_rounded),
            color: onNext == null
                ? AppColors.muted.withValues(alpha: .35)
                : AppColors.ink,
          ),
        ],
      ),
    );
  }
}

/// A caption that names which kind of money the cards below it show.
class _GroupLabel extends StatelessWidget {
  const _GroupLabel({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
      child: Row(
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: .3,
              color: AppColors.inkSoft,
            ),
          ),
        ],
      ),
    );
  }
}
