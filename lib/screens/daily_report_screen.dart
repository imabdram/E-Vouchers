import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../spacing.dart';
import '../state.dart';
import '../vouchers.dart';
import '../widgets.dart';

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

class DailyReportScreen extends StatefulWidget {
  const DailyReportScreen({super.key, required this.state});

  final AppState state;

  @override
  State<DailyReportScreen> createState() => _DailyReportScreenState();
}

class _DailyReportScreenState extends State<DailyReportScreen> {
  late DateTime _day;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _day = DateTime(now.year, now.month, now.day);
  }

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  bool get _isToday => sameDay(_day, _today);

  void _select(DateTime day) {
    final clean = DateTime(day.year, day.month, day.day);
    if (clean.isAfter(_today)) return;
    setState(() => _day = clean);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2024),
      lastDate: _today,
      helpText: 'Select a day',
    );
    if (picked != null) _select(picked);
  }

  @override
  Widget build(BuildContext context) {
    // The day's vouchers are computed once per build, not once per widget.
    final vouchers = widget.state.dayVouchers(_day);
    final total = vouchers.fold<double>(0, (sum, v) => sum + v.amount);
    final average = vouchers.isEmpty ? 0.0 : total / vouchers.length;
    // Airtime sold out this day, net of its reversals. Memoised in AppState,
    // so changing the date through the arrows, the calendar or the strip all
    // read the same cache.
    final sales = widget.state.salesForDay(_day);

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        PageHeader(
          eyebrow: 'Daily report',
          title: '${_weekdays[_day.weekday - 1]}, ${_day.day} ${shortMonth(_day.month)}',
          subtitle: 'Daily e-voucher total',
          trailing: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _pickDate,
              child: Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.line),
                ),
                child: const Icon(Icons.calendar_month_rounded,
                    color: AppColors.ink, size: 21),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => _select(_day.subtract(const Duration(days: 1))),
                  icon: const Icon(Icons.chevron_left_rounded),
                  color: AppColors.ink,
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        '${_day.day} ${monthLabel(_day.month)} ${_day.year}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        _isToday ? 'Today' : 'Tap the calendar to jump',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: _isToday ? AppColors.brand : AppColors.muted,
                          fontWeight: _isToday ? FontWeight.w700 : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _isToday
                      ? null
                      : () => _select(_day.add(const Duration(days: 1))),
                  icon: const Icon(Icons.chevron_right_rounded),
                  color: _isToday
                      ? AppColors.muted.withValues(alpha: .35)
                      : AppColors.ink,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
          child: _WeekStrip(
            selected: _day,
            state: widget.state,
            onSelect: _select,
          ),
        ),
        const SizedBox(height: AppSpace.card),
        // Money in and money out, side by side.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: MetricTile(
                  label: 'E-vouchers',
                  value: money(total),
                  caption: '${vouchers.length} received · avg ${money(average)}',
                  icon: Icons.download_rounded,
                  color: AppColors.green,
                  semanticsLabel: 'E-vouchers received this day, ${money(total)}, '
                      '${vouchers.length} received',
                ),
              ),
              const SizedBox(width: AppSpace.tight),
              Expanded(
                child: MetricTile(
                  label: 'Sales',
                  value: money(sales.net),
                  caption: '${sales.count} sold'
                      '${sales.reversalCount > 0 ? ' · ${sales.reversalCount} reversed' : ''}',
                  icon: Icons.upload_rounded,
                  color: AppColors.violet,
                  semanticsLabel: 'Airtime sales this day, net of reversals, '
                      '${money(sales.net)}, ${sales.count} sales',
                ),
              ),
            ],
          ),
        ),
        if (sales.reversalCount > 0)
          Padding(
            padding: const EdgeInsets.only(
                top: AppSpace.tight, left: AppSpace.section, right: AppSpace.section),
            child: Row(
              children: [
                const Icon(Icons.undo_rounded, size: 14, color: AppColors.muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${money(sales.reversalTotal)} credited back for '
                    '${sales.reversalCount == 1 ? 'a sale that was undone' : 'sales that were undone'} '
                    '- already taken out of Sales above',
                    style: const TextStyle(
                        fontSize: 12, height: 1.35, color: AppColors.muted),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 22),
        SectionHeader(
          title: 'Transactions',
          caption: '${vouchers.length} received on this day',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
          child: CardSurface(
            padding: EdgeInsets.zero,
            child: vouchers.isEmpty
                ? const EmptyState(
                    icon: Icons.event_busy_outlined,
                    title: 'No vouchers on this day',
                    message:
                        'Pick another date with the arrows or the calendar. '
                        'Imported statement rows appear here too.',
                  )
                : Column(
                    children: [
                      for (var i = 0; i < vouchers.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        VoucherRow(voucher: vouchers[i]),
                      ],
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.selected,
    required this.state,
    required this.onSelect,
  });

  final DateTime selected;
  final AppState state;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final monday = selected.subtract(Duration(days: selected.weekday - 1));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: _WeekDay(
                day: monday.add(Duration(days: i)),
                isSelected: sameDay(monday.add(Duration(days: i)), selected),
                hasData: state.dayVouchers(monday.add(Duration(days: i))).isNotEmpty,
                isFuture: monday.add(Duration(days: i)).isAfter(DateTime.now()),
                onTap: () => onSelect(monday.add(Duration(days: i))),
              ),
            ),
        ],
      ),
    );
  }
}

class _WeekDay extends StatelessWidget {
  const _WeekDay({
    required this.day,
    required this.isSelected,
    required this.hasData,
    required this.isFuture,
    required this.onTap,
  });

  final DateTime day;
  final bool isSelected;
  final bool hasData;
  final bool isFuture;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isSelected
        ? Colors.white
        : isFuture
            ? AppColors.muted.withValues(alpha: .4)
            : AppColors.ink;
    return GestureDetector(
      onTap: isFuture ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.ink : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              weekdayNames[day.weekday - 1].toUpperCase(),
              style: TextStyle(
                fontSize: 8.5,
                fontWeight: FontWeight.w700,
                color: isSelected ? Colors.white70 : AppColors.muted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${day.day}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              width: 4,
              height: 4,
              decoration: BoxDecoration(
                color: hasData
                    ? (isSelected ? Colors.white : AppColors.brand)
                    : Colors.transparent,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
