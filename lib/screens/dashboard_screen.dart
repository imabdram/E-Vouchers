import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../spacing.dart';
import '../goal.dart';
import '../state.dart';
import '../vouchers.dart';
import '../widgets.dart';
import 'goal_card.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.state,
    required this.goal,
    required this.onOpenMonthly,
    required this.onOpenMenu,
  });

  final AppState state;
  final GoalController goal;
  final VoidCallback onOpenMonthly;
  final VoidCallback onOpenMenu;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late int _selectedDay = DateTime.now().day;

  @override
  void initState() {
    super.initState();
    if (!widget.goal.loaded) {
      widget.goal.load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final month = state.thisMonth;
    final now = DateTime.now();
    final selectedAmount = month.byDay[_selectedDay] ?? 0;
    final selectedCount = month.byDayCount[_selectedDay] ?? 0;

    // First read of the database: show the page's shape, not a page of zeros.
    if (state.loading && state.vouchers.isEmpty) {
      return const _DashboardSkeleton();
    }

    return RefreshIndicator(
      color: AppColors.brand,
      onRefresh: () => state.refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          PageHeader(
            eyebrow: 'E-vouchers',
            title: 'Your e-vouchers',
            subtitle: 'Received from the 913 SMS on this phone',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _IconButton(
                  busy: state.loading || state.syncing,
                  icon: Icons.refresh_rounded,
                  tooltip: 'Refresh',
                  onTap: () => state.refresh(),
                ),
                const SizedBox(width: 8),
                _IconButton(
                  icon: Icons.menu_rounded,
                  tooltip: 'Menu',
                  onTap: widget.onOpenMenu,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          if (state.denied)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.section, 0, 20, 16),
              child: _PermissionCard(onAllow: () => state.refresh()),
            ),
          if (state.error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.section, 0, 20, 16),
              child: _ErrorCard(
                message: state.error!,
                onRetry: () => state.refresh(),
              ),
            ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
            child: _HeroCard(state: state, month: month),
          ),
          const SizedBox(height: AppSpace.card),

          // Money in is not money out: the two are shown side by side so the
          // seller never reads a sale as a voucher.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: MetricTile(
                    label: 'Vouchers today',
                    value: money(state.todayTotal),
                    caption: '${state.todayCount} received',
                    icon: Icons.download_rounded,
                    color: AppColors.green,
                    semanticsLabel: 'E-vouchers received today, '
                        '${money(state.todayTotal)}, ${state.todayCount} received',
                  ),
                ),
                const SizedBox(width: AppSpace.tight),
                Expanded(
                  child: MetricTile(
                    label: 'Sales today',
                    value: money(state.todaySalesFigures.net),
                    caption: '${state.todaySalesFigures.count} airtime sold',
                    icon: Icons.upload_rounded,
                    color: AppColors.violet,
                    semanticsLabel: 'Airtime sales today, net of reversals, '
                        '${money(state.todaySalesFigures.net)}, '
                        '${state.todaySalesFigures.count} sales',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
            child: AnimatedBuilder(
              animation: widget.goal,
              builder: (context, _) => GoalCard(
                goal: widget.goal,
                monthTotal: month.total,
                monthLabelText: monthLabel(now.month),
              ),
            ),
          ),
          const SizedBox(height: 22),

          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.section, 0, 20, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${monthLabel(now.month)} earnings',
                        style: AppText.sectionTitle,
                      ),
                      const SizedBox(height: 3),
                      const Text('Tap a day to see its total', style: AppText.caption),
                    ],
                  ),
                ),
                Text(
                  money(month.total),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
            child: CardSurface(
              padding: const EdgeInsets.fromLTRB(AppSpace.section, 16, 14, 12),
              child: Column(
                children: [
                  DailyBarChart(
                    report: month,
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
                          '$_selectedDay ${shortMonth(now.month)}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '$selectedCount voucher${selectedCount == 1 ? '' : 's'}',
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
            title: 'Recent',
            actionLabel: 'Monthly report',
            onAction: widget.onOpenMonthly,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
            child: CardSurface(
              padding: EdgeInsets.zero,
              child: state.vouchers.isEmpty
                  ? const EmptyState(
                      icon: Icons.sms_outlined,
                      title: 'No vouchers yet',
                      message:
                          'Open the app with the SIM that receives 913 messages. '
                          'Every voucher already in the inbox is read on refresh.',
                    )
                  : Column(
                      children: [
                        for (var i = 0;
                            i < (state.vouchers.length < 5 ? state.vouchers.length : 5);
                            i++) ...[
                          if (i > 0) const Divider(height: 1),
                          VoucherRow(voucher: state.vouchers[i]),
                        ],
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 16),
          _ScanFooter(state: state),
        ],
      ),
    );
  }
}

/// Home in grey while the first read of the database finishes.
class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: AppSpace.section),
        children: [
          const PageHeader(
            eyebrow: 'E-vouchers',
            title: 'Your e-vouchers',
            subtitle: 'Received from the 913 SMS on this phone',
          ),
          const SizedBox(height: AppSpace.card),
          // The red hero card, in neutral grey.
          Padding(
            padding: AppSpace.block,
            child: Container(
              height: 190,
              padding: AppSpace.cardPadding,
              decoration: BoxDecoration(
                color: AppColors.line,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  SkeletonBox(width: 120, height: 22, radius: 8),
                  Spacer(),
                  SkeletonBox(width: 160, height: 40, radius: 8),
                  SizedBox(height: AppSpace.card),
                  SkeletonBox(width: 200, height: 26, radius: 6),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpace.card),
          Padding(
            padding: AppSpace.block,
            child: const SkeletonCard(height: 110),
          ),
          const SizedBox(height: AppSpace.card),
          Padding(
            padding: AppSpace.block,
            child: const SkeletonBox(width: 150, height: 14, radius: 4),
          ),
          const SizedBox(height: AppSpace.card),
          Padding(
            padding: AppSpace.block,
            child: CardSurface(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < 4; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    const SkeletonRow(),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IconButton extends StatelessWidget {
  const _IconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.busy = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: busy ? null : onTap,
        child: Tooltip(
          message: tooltip,
          child: Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.line),
            ),
            child: busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.brand,
                    ),
                  )
                : Icon(icon, color: AppColors.ink, size: 21),
          ),
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.state, required this.month});

  final AppState state;
  final MonthReport month;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.heroStart, AppColors.heroEnd],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.brand.withValues(alpha: .22),
            blurRadius: 26,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -60,
            top: -70,
            child: _glow(200, Colors.white.withValues(alpha: .10)),
          ),
          Positioned(
            right: 60,
            bottom: -90,
            child: _glow(170, AppColors.brandDark.withValues(alpha: .45)),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .18),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'THIS MONTH',
                        style: TextStyle(
                          fontSize: 9.5,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${monthLabel(now.month)} ${now.year}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.white70,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    const Icon(Icons.trending_up_rounded,
                        color: Colors.white54, size: 18),
                  ],
                ),
                const SizedBox(height: 18),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    money(month.total),
                    style: const TextStyle(
                      fontSize: 48,
                      height: 1,
                      letterSpacing: -1.4,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Container(height: 1, color: Colors.white.withValues(alpha: .22)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'TODAY',
                            style: TextStyle(
                              fontSize: 9,
                              letterSpacing: .9,
                              fontWeight: FontWeight.w700,
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            money(state.todayTotal),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 24,
                              height: 1,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _divider(),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'AVG / DAY',
                            style: TextStyle(
                              fontSize: 9,
                              letterSpacing: .9,
                              fontWeight: FontWeight.w700,
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            money(month.averagePerDay),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider() => Container(
        width: 1,
        height: 44,
        margin: const EdgeInsets.symmetric(horizontal: AppSpace.section),
        color: Colors.white.withValues(alpha: .22),
      );

  Widget _glow(double size, Color color) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({required this.onAllow});

  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    return CardSurface(
      color: const Color(0xFFFFF7E6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.mark_email_unread_outlined,
                  color: AppColors.gold, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'SMS access is off',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'The app reads the 913 messages on this phone to build the totals. '
            'They never leave the device except to your own sync account.',
            style: TextStyle(fontSize: 12.5, height: 1.4, color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.brand),
            onPressed: onAllow,
            child: const Text('Allow SMS access'),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return CardSurface(
      color: const Color(0xFFFDECEE),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.brandDark, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 12.5, color: AppColors.brandDark),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

class _ScanFooter extends StatelessWidget {
  const _ScanFooter({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final checked = state.checkedAt;
    final time = checked == null ? 'not yet' : formatTime(checked);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.done_all_rounded, size: 14, color: AppColors.green),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${state.lastSync.read} messages scanned · '
                  '${state.lastSync.parsed} vouchers found · checked $time',
                  style: const TextStyle(fontSize: 11, color: AppColors.muted),
                ),
              ),
            ],
          ),
          if (state.lastSync.unrecognised.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: AppSpace.cardPadding,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7E6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${state.lastSync.unrecognised.length} message(s) from 913 not recognised',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'They are skipped, not counted. If a voucher is missing from '
                    'the total, import the operator statement from Settings.',
                    style: TextStyle(fontSize: 11, color: AppColors.muted, height: 1.35),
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
