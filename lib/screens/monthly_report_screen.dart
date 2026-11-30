import 'package:flutter/material.dart';

import '../app_theme.dart';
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
    final day = DateTime(_month.year, _month.month, _selectedDay);
    final transactions = widget.state.vouchersOn(day)
      ..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));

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
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: _MonthSwitcher(
            month: _month,
            onPrevious: () => _shiftMonth(-1),
            onNext: _isCurrentMonth ? null : () => _shiftMonth(1),
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Expanded(
                child: StatCard(
                  label: 'Total',
                  value: money(report.total),
                  caption: 'this month',
                  icon: Icons.payments_outlined,
                  color: AppColors.brand,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatCard(
                  label: 'Vouchers',
                  value: '${report.count}',
                  caption: 'received',
                  icon: Icons.receipt_long_outlined,
                  color: AppColors.violet,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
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
              const SizedBox(width: 10),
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
        const SizedBox(height: 22),

        SectionHeader(
          title: 'Daily earnings',
          caption: 'Tap a bar to see that day',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: CardSurface(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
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
                          '${transactions.length} voucher${transactions.length == 1 ? '' : 's'}',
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
          title: 'Daily breakdown',
          caption: '$_selectedDay ${monthLabel(_month.month)} · '
              '${transactions.length} transaction${transactions.length == 1 ? '' : 's'}',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: CardSurface(
            padding: EdgeInsets.zero,
            child: transactions.isEmpty
                ? const EmptyState(
                    icon: Icons.event_busy_outlined,
                    title: 'Nothing on this day',
                    message: 'Tap another bar in the chart above.',
                  )
                : Column(
                    children: [
                      for (var i = 0; i < transactions.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        VoucherRow(voucher: transactions[i]),
                      ],
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: FilledButton.icon(
            onPressed: _exporting ? null : _export,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.ink,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            icon: const Icon(Icons.download_rounded, size: 19),
            label: Text(
              _exporting ? 'Preparing…' : 'Export & share Excel',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            'Summary, Daily and Transactions sheets.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: AppColors.muted),
          ),
        ),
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
