import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../state.dart';
import '../vouchers.dart';
import '../widgets.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.state,
    required this.onOpenMonthly,
    required this.onOpenHistory,
  });

  final AppState state;
  final VoidCallback onOpenMonthly;
  final VoidCallback onOpenHistory;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late int _selectedDay = DateTime.now().day;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final month = state.thisMonth;
    final now = DateTime.now();
    final selectedAmount = month.byDay[_selectedDay] ?? 0;
    final selectedCount = month.byDayCount[_selectedDay] ?? 0;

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
            trailing: _RefreshButton(
              busy: state.loading || state.syncing,
              onTap: () => state.refresh(),
            ),
          ),
          const SizedBox(height: 18),

          if (state.denied)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: _PermissionCard(onAllow: () => state.refresh()),
            ),
          if (state.error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: _ErrorCard(
                message: state.error!,
                onRetry: () => state.refresh(),
              ),
            ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: _HeroCard(state: state, month: month),
          ),
          const SizedBox(height: 12),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: StatCard(
                    label: 'Today',
                    value: money(state.todayTotal),
                    caption:
                        '${state.todayCount} voucher${state.todayCount == 1 ? '' : 's'}',
                    icon: Icons.today_rounded,
                    color: AppColors.brand,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatCard(
                    label: 'This month',
                    value: '${month.count}',
                    caption: '${money(month.total)} received',
                    icon: Icons.receipt_long_outlined,
                    color: AppColors.green,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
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
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: CardSurface(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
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
            actionLabel: 'See history',
            onAction: widget.onOpenHistory,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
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

class _RefreshButton extends StatelessWidget {
  const _RefreshButton({required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: busy ? null : onTap,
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
              : const Icon(Icons.refresh_rounded, color: AppColors.ink, size: 21),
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
            color: AppColors.ink.withValues(alpha: .18),
            blurRadius: 26,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -46,
            top: -56,
            child: _glow(170, AppColors.brand.withValues(alpha: .38)),
          ),
          Positioned(
            right: 34,
            bottom: -70,
            child: _glow(140, Colors.white.withValues(alpha: .05)),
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
                        color: Colors.white.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'THIS MONTH',
                        style: TextStyle(
                          fontSize: 9.5,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w800,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${monthLabel(now.month)} ${now.year}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.white54,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    const Icon(Icons.trending_up_rounded,
                        color: Colors.white38, size: 18),
                  ],
                ),
                const SizedBox(height: 20),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    money(month.total),
                    style: const TextStyle(
                      fontSize: 42,
                      height: 1,
                      letterSpacing: -1.2,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${month.count} voucher${month.count == 1 ? '' : 's'} · '
                  '${state.todayCount} today',
                  style: const TextStyle(fontSize: 12, color: Colors.white60),
                ),
                const SizedBox(height: 18),
                Container(height: 1, color: Colors.white.withValues(alpha: .1)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _HeroMetric(label: 'TODAY', value: money(state.todayTotal)),
                    _divider(),
                    _HeroMetric(
                      label: 'AVG / VOUCHER',
                      value: money(month.averagePerVoucher),
                    ),
                    _divider(),
                    _HeroMetric(label: 'AVG / DAY', value: money(month.averagePerDay)),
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
        height: 32,
        margin: const EdgeInsets.symmetric(horizontal: 12),
        color: Colors.white.withValues(alpha: .1),
      );

  Widget _glow(double size, Color color) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 8.5,
              letterSpacing: .8,
              fontWeight: FontWeight.w700,
              color: Colors.white38,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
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
      padding: const EdgeInsets.symmetric(horizontal: 20),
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
              padding: const EdgeInsets.all(12),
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
