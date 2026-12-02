import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../state.dart';
import '../vouchers.dart';
import '../widgets.dart';

enum _Ranking { frequent, paid }

/// Customers built from the sale messages ("You sell ... to [number]").
/// Two views inside: the most frequent buyers and the ones who paid the most,
/// for any month.
class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key, required this.state});

  final AppState state;

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  late DateTime _month;
  _Ranking _ranking = _Ranking.frequent;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  bool get _isCurrentMonth {
    final now = DateTime.now();
    return _month.year == now.year && _month.month == now.month;
  }

  void _shiftMonth(int delta) {
    final next = DateTime(_month.year, _month.month + delta);
    final now = DateTime.now();
    if (next.isAfter(DateTime(now.year, now.month))) return;
    setState(() => _month = next);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final report = state.customerReportFor(_month.year, _month.month);
    final list = _ranking == _Ranking.frequent ? report.byFrequency : report.byAmount;

    return RefreshIndicator(
      color: AppColors.brand,
      onRefresh: () => state.refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          const PageHeader(
            eyebrow: 'Customers',
            title: 'Your customers',
            subtitle: 'Built from the sale messages on this phone',
          ),
          const SizedBox(height: 16),

          // ------------------------------------------------ month navigation
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.line),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => _shiftMonth(-1),
                    icon: const Icon(Icons.chevron_left_rounded),
                    color: AppColors.ink,
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          '${monthLabel(_month.month)} ${_month.year}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          _isCurrentMonth ? 'This month' : 'Past month',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: _isCurrentMonth ? AppColors.brand : AppColors.muted,
                            fontWeight:
                                _isCurrentMonth ? FontWeight.w700 : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _isCurrentMonth ? null : () => _shiftMonth(1),
                    icon: const Icon(Icons.chevron_right_rounded),
                    color: _isCurrentMonth
                        ? AppColors.muted.withValues(alpha: .35)
                        : AppColors.ink,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // ------------------------------------------------------ month totals
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: StatCard(
                    label: 'Sales',
                    value: money(report.total),
                    caption:
                        '${report.count} sale${report.count == 1 ? '' : 's'}',
                    icon: Icons.payments_outlined,
                    color: AppColors.green,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatCard(
                    label: 'Customers',
                    value: '${report.customers}',
                    caption: 'avg ${money(report.average)} / sale',
                    icon: Icons.people_outline_rounded,
                    color: AppColors.violet,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // ------------------------------------------------------------ tabs
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: _RankingTabs(
              value: _ranking,
              onChanged: (value) => setState(() => _ranking = value),
            ),
          ),
          const SizedBox(height: 14),

          // -------------------------------------------------------- spotlight
          if (report.topPayer != null && report.topFrequent != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _Highlight(
                stat: _ranking == _Ranking.frequent
                    ? report.topFrequent!
                    : report.topPayer!,
                frequent: _ranking == _Ranking.frequent,
                monthTotal: report.total,
              ),
            ),
          const SizedBox(height: 14),

          // ----------------------------------------------------------- list
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: CardSurface(
              padding: EdgeInsets.zero,
              child: list.isEmpty
                  ? EmptyState(
                      icon: Icons.people_outline_rounded,
                      title: 'No sales in ${monthLabel(_month.month)}',
                      message: 'Customers appear here once sale messages arrive '
                          'from the operator.',
                    )
                  : Column(
                      children: [
                        for (var i = 0; i < list.length; i++) ...[
                          if (i > 0) const Divider(height: 1, indent: 62),
                          _CustomerRow(
                            rank: i + 1,
                            stat: list[i],
                            frequent: _ranking == _Ranking.frequent,
                            share: report.total == 0
                                ? 0
                                : (_ranking == _Ranking.frequent
                                    ? list[i].count / list.first.count
                                    : list[i].total / list.first.total),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'Today: ${money(state.todaySalesTotal)} from '
              '${state.todaySalesCount} sale${state.todaySalesCount == 1 ? '' : 's'}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: AppColors.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _RankingTabs extends StatelessWidget {
  const _RankingTabs({required this.value, required this.onChanged});

  final _Ranking value;
  final ValueChanged<_Ranking> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEBEEF3),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          _Tab(
            label: 'Most frequent',
            icon: Icons.repeat_rounded,
            selected: value == _Ranking.frequent,
            onTap: () => onChanged(_Ranking.frequent),
          ),
          _Tab(
            label: 'Most paid',
            icon: Icons.workspace_premium_rounded,
            selected: value == _Ranking.paid,
            onTap: () => onChanged(_Ranking.paid),
          ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .06),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon,
                  size: 15,
                  color: selected ? AppColors.brand : AppColors.muted),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? AppColors.ink : AppColors.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Highlight extends StatelessWidget {
  const _Highlight({
    required this.stat,
    required this.frequent,
    required this.monthTotal,
  });

  final CustomerStat stat;
  final bool frequent;
  final double monthTotal;

  @override
  Widget build(BuildContext context) {
    final color = frequent ? AppColors.violet : AppColors.gold;
    final soft = frequent ? AppColors.violetSoft : AppColors.goldSoft;
    final share = monthTotal == 0 ? 0.0 : stat.total / monthTotal;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                frequent ? Icons.repeat_rounded : Icons.workspace_premium_rounded,
                size: 15,
                color: color,
              ),
              const SizedBox(width: 6),
              Text(
                frequent ? 'MOST FREQUENT' : 'MOST PAID',
                style: TextStyle(
                  fontSize: 9.5,
                  letterSpacing: .7,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      stat.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${stat.count} sale${stat.count == 1 ? '' : 's'} · '
                      'last ${formatDate(stat.lastAt)}',
                      style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    money(stat.total),
                    style: const TextStyle(
                      fontSize: 20,
                      height: 1,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${(share * 100).round()}% of month',
                    style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CustomerRow extends StatelessWidget {
  const _CustomerRow({
    required this.rank,
    required this.stat,
    required this.frequent,
    required this.share,
  });

  final int rank;
  final CustomerStat stat;
  final bool frequent;
  final double share;

  @override
  Widget build(BuildContext context) {
    final color = frequent ? AppColors.violet : AppColors.brand;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
      child: Row(
        children: [
          SizedBox(
            width: 20,
            child: Text(
              '$rank',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.muted,
              ),
            ),
          ),
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .12),
              shape: BoxShape.circle,
            ),
            child: Text(
              stat.initials,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stat.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${stat.count} sale${stat.count == 1 ? '' : 's'} · '
                  'avg ${money(stat.average)}',
                  style: AppText.caption,
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: share.clamp(0, 1),
                    minHeight: 4,
                    backgroundColor: AppColors.line,
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            money(stat.total),
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
