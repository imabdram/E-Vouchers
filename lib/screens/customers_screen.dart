import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_theme.dart';
import '../spacing.dart';
import '../customer_names.dart';
import '../state.dart';
import '../vouchers.dart';
import '../widgets.dart';

enum _Ranking { frequent, paid }

/// Asks for a customer's name in a small dialog. Returns the typed value
/// (empty means "remove the name"), or null when cancelled.
Future<String?> promptCustomerName({
  required BuildContext context,
  required String number,
  String current = '',
}) async {
  final controller = TextEditingController(text: current);
  try {
    return await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Customer name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            hintText: number,
            helperText: 'Leave empty to show the number again',
          ),
          onSubmitted: (value) => Navigator.pop(dialogContext, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.brand),
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  } finally {
    // Disposed only after the route is gone; doing it while the field still
    // paints threw "TextEditingController was used after being disposed".
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
  }
}

/// Customers built from the sale messages ("You sell ... to [number]").
/// Two views inside: the most frequent buyers and the ones who paid the most,
/// for any month. Reversals are subtracted from the customer who bought the
/// original sale.
class CustomersScreen extends StatefulWidget {
  const CustomersScreen({
    super.key,
    required this.state,
    required this.names,
  });

  final AppState state;
  final CustomerNames names;

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  late DateTime _month;
  _Ranking _ranking = _Ranking.frequent;

  /// Free-text filter over number and name. The search box ignores a leading 0.
  final _search = TextEditingController();

  /// The list starts at 10 and grows by 10 with "Show more".
  int _visible = 10;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    if (!widget.names.loaded) widget.names.load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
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
      _visible = 10;
    });
  }

  void _selectRanking(_Ranking value) {
    setState(() {
      _ranking = value;
      _visible = 10;
    });
  }

  /// The rows matching the search box, before paging.
  List<CustomerStat> _filtered(List<CustomerStat> rows) {
    final q = _search.text.trim();
    if (q.isEmpty) return rows;
    return rows
        .where((c) => customerMatches(q, number: c.number, name: c.name))
        .toList();
  }


  @override
  Widget build(BuildContext context) {
    // First read of the database: show the page's shape, not an empty page.
    if (widget.state.loading && widget.state.sales.isEmpty) {
      return const CustomersSkeleton();
    }
    // Only the month band is rebuilt while typing: the text field keeps its
    // focus and caret, and the heavy report is not recomputed for it.
    return AnimatedBuilder(
      animation: _search,
      builder: (context, _) => _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.names,
      builder: (context, _) {
        final state = widget.state;
        final report = state.customerReportFor(
          _month.year,
          _month.month,
          names: widget.names.names,
        );
        final ranking = _ranking == _Ranking.frequent
            ? report.byFrequency
            : report.byAmount;
        final all = _filtered(ranking);
        final list = all.take(_visible).toList();
        final remaining = all.length - list.length;
        final searching = _search.text.trim().isNotEmpty;

        return RefreshIndicator(
          color: AppColors.brand,
          onRefresh: () => state.refresh(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: AppSpace.section),
            children: [
              const PageHeader(
                eyebrow: 'Customers',
                title: 'Your customers',
                subtitle: 'Built from the sale messages on this phone',
              ),
              const SizedBox(height: AppSpace.card),

              // ---------------------------------------------- month navigation
              Padding(
                padding: AppSpace.block,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.tight, vertical: AppSpace.tight),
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
                                color: _isCurrentMonth
                                    ? AppColors.brand
                                    : AppColors.muted,
                                fontWeight: _isCurrentMonth
                                    ? FontWeight.w700
                                    : FontWeight.w400,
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
              const SizedBox(height: AppSpace.card),

              // -------------------------------------------- sales and customers
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _TotalBox(
                        label: 'Sales',
                        value: money(report.total),
                        caption: '${report.count} sale${report.count == 1 ? '' : 's'}',
                        icon: Icons.payments_outlined,
                        color: AppColors.green,
                        small: _SmallLine(
                          label: 'Today',
                          value: money(report.todayTotal),
                          caption: '${report.todayCount} sale'
                              '${report.todayCount == 1 ? '' : 's'}',
                          color: AppColors.green,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _TotalBox(
                        label: 'Customers',
                        value: '${report.customers}',
                        caption: 'this month',
                        icon: Icons.people_outline_rounded,
                        color: AppColors.violet,
                        small: _SmallLine(
                          label: 'New today',
                          value: '${report.newToday}',
                          caption: 'first buy in 90 days',
                          color: AppColors.violet,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.card),

              // Reversals: small and secondary, as a thin strip.
              Padding(
                padding: AppSpace.block,
                child: _ReversalStrip(
                  monthTotal: report.reversalTotal,
                  monthCount: report.reversalCount,
                  todayTotal: report.todayReversalTotal,
                  todayCount: report.todayReversalCount,
                ),
              ),
              const SizedBox(height: AppSpace.tight),

              // --------------------------------------------------- search box
              Padding(
                padding: AppSpace.block,
                child: _SearchField(controller: _search),
              ),
              const SizedBox(height: AppSpace.tight),
              Padding(
                padding: AppSpace.block,
                child: Text(
                  'avg ${money(report.average)} per sale',
                  style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
                ),
              ),
              const SizedBox(height: AppSpace.card),

              // ------------------------------------------------------- tabs
              Padding(
                padding: AppSpace.block,
                child: _RankingTabs(value: _ranking, onChanged: _selectRanking),
              ),
              const SizedBox(height: AppSpace.card),

              // -------------------------------------------- highlighted #1
              if (all.isNotEmpty && !searching)
                Padding(
                  padding: AppSpace.block,
                  child: _Highlight(
                    stat: all.first,
                    frequent: _ranking == _Ranking.frequent,
                    monthTotal: report.total,
                  ),
                ),
              if (all.isNotEmpty && !searching) const SizedBox(height: AppSpace.card),

              // ------------------------------------------------------- list
              Padding(
                padding: AppSpace.block,
                child: CardSurface(
                  padding: EdgeInsets.zero,
                  child: list.isEmpty
                      ? EmptyState(
                          icon: searching
                              ? Icons.search_off_rounded
                              : Icons.people_outline_rounded,
                          title: searching
                              ? 'No customer matches'
                              : 'No sales in ${monthLabel(_month.month)}',
                          message: searching
                              ? 'Nothing found for "${_search.text.trim()}". '
                                  'Make sure it is a customer of this month.'
                              : 'Customers appear here once sale messages '
                                  'arrive from the operator.',
                        )
                      : Column(
                          children: [
                            for (var i = 0; i < list.length; i++) ...[
                              if (i > 0) const Divider(height: 1, indent: 34),
                              _CustomerRow(
                                rank: i + 1,
                                stat: list[i],
                                frequent: _ranking == _Ranking.frequent,
                                share: _shareOf(list[i], all.first, _ranking),
                                onTap: () => _openCustomer(list[i]),
                                onLongPress: () => _renameInline(list[i]),
                              ),
                            ],
                          ],
                        ),
                ),
              ),
              if (remaining > 0)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                      AppSpace.section, AppSpace.tight, AppSpace.section, 0),
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.ink,
                      side: const BorderSide(color: AppColors.line),
                      minimumSize: const Size.fromHeight(kTouchTarget),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    onPressed: () => setState(() => _visible += 10),
                    icon: const Icon(Icons.expand_more_rounded, size: 18),
                    label: Text(
                      'Show more (${remaining > 10 ? 10 : remaining} of $remaining)',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              const SizedBox(height: AppSpace.section),
              _BuyerLists(
                boughtOnce: _filtered(report.boughtOnce),
                longGone: _filtered(report.longGone),
                onTap: _openCustomer,
                onLongPress: _renameInline,
              ),
            ],
          ),
        );
      },
    );
  }

  /// Long-press a row to type a name in place; the sheet is not opened.
  Future<void> _renameInline(CustomerStat stat) async {
    final saved = await promptCustomerName(
      context: context,
      number: stat.number,
      current: widget.names.nameFor(stat.number) ?? '',
    );
    if (saved == null) return;
    await widget.names.setName(stat.number, saved);
    if (mounted) setState(() {});
  }

  double _shareOf(CustomerStat stat, CustomerStat top, _Ranking ranking) {
    if (ranking == _Ranking.frequent) {
      return top.count == 0 ? 0 : stat.count / top.count;
    }
    return top.total == 0 ? 0 : stat.total / top.total;
  }

  Future<void> _openCustomer(CustomerStat stat) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CustomerSheet(
        state: widget.state,
        names: widget.names,
        number: stat.number,
      ),
    );
    if (mounted) setState(() {});
  }
}

/// The search box. It owns its own rebuild, so typing never rebuilds the
/// report above or below it.
class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        textInputAction: TextInputAction.search,
        keyboardType: TextInputType.phone,
        decoration: InputDecoration(
          hintText: 'Search number or name',
          helperText: 'Leading 0 is ignored: 0717102026 = 717102026',
          helperStyle: const TextStyle(fontSize: 10.5, color: AppColors.muted),
          prefixIcon: const Icon(Icons.search_rounded, size: 20),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear',
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: controller.clear,
                ),
        ),
      ),
    );
  }
}

// =============================================================================
// loading skeleton
// =============================================================================

/// The Customers page in grey while the first read of the database finishes.
class CustomersSkeleton extends StatelessWidget {
  const CustomersSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: AppSpace.section),
        children: [
          const PageHeader(
            eyebrow: 'Customers',
            title: 'Your customers',
            subtitle: 'Built from the sale messages on this phone',
          ),
          const SizedBox(height: AppSpace.card),
          Padding(
            padding: AppSpace.block,
            child: CardSurface(
              child: const Row(
                children: [
                  SkeletonBox(width: 28, height: 28, radius: 6),
                  SizedBox(width: AppSpace.card),
                  Expanded(child: SkeletonBox(height: 16, radius: 5)),
                  SizedBox(width: AppSpace.card),
                  SkeletonBox(width: 28, height: 28, radius: 6),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpace.card),
          Padding(
            padding: AppSpace.block,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Expanded(child: SkeletonCard(height: 150)),
                SizedBox(width: AppSpace.card),
                Expanded(child: SkeletonCard(height: 150)),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.card),
          Padding(
            padding: AppSpace.block,
            child: const SkeletonBox(height: 40, radius: 14),
          ),
          const SizedBox(height: AppSpace.card),
          Padding(
            padding: AppSpace.block,
            child: const SkeletonBox(height: 44, radius: 12),
          ),
          const SizedBox(height: AppSpace.card),
          Padding(
            padding: AppSpace.block,
            child: CardSurface(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < 6; i++) ...[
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

// =============================================================================
// total boxes
// =============================================================================

/// A month total with a smaller "today" box attached underneath.
class _TotalBox extends StatelessWidget {
  const _TotalBox({
    required this.label,
    required this.value,
    required this.caption,
    required this.icon,
    required this.color,
    required this.small,
  });

  final String label;
  final String value;
  final String caption;
  final IconData icon;
  final Color color;
  final Widget small;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: AppSpace.cardPadding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 20,
              height: 1,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: AppColors.inkSoft,
            ),
          ),
          const SizedBox(height: 2),
          Text(caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, color: AppColors.muted)),
          const SizedBox(height: 10),
          small,
        ],
      ),
    );
  }
}

class _SmallLine extends StatelessWidget {
  const _SmallLine({
    required this.label,
    required this.value,
    required this.caption,
    required this.color,
  });

  final String label;
  final String value;
  final String caption;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 8.5,
              letterSpacing: .7,
              fontWeight: FontWeight.w700,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              height: 1,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 9.5, color: AppColors.muted)),
        ],
      ),
    );
  }
}


// =============================================================================
// reversal strip
// =============================================================================

/// Reversals are a correction, not a headline, so they get a thin strip:
/// this month on the left, today on the right.
class _ReversalStrip extends StatelessWidget {
  const _ReversalStrip({
    required this.monthTotal,
    required this.monthCount,
    required this.todayTotal,
    required this.todayCount,
  });

  final double monthTotal;
  final int monthCount;
  final double todayTotal;
  final int todayCount;

  @override
  Widget build(BuildContext context) {
    final color = monthCount == 0 ? AppColors.muted : AppColors.brand;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          const Icon(Icons.undo_rounded, size: 14, color: AppColors.muted),
          const SizedBox(width: 7),
          const Text(
            'Reversals',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              monthCount == 0 ? 'none this month' : '-${money(monthTotal)} ($monthCount)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color),
            ),
          ),
          Text(
            todayCount == 0 ? 'today none' : 'today -${money(todayTotal)}',
            style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// bought once / long gone
// =============================================================================

/// The month's newcomers and the regulars who stopped buying, as one table
/// whose rows switch between the two lists.
class _BuyerLists extends StatefulWidget {
  const _BuyerLists({
    required this.boughtOnce,
    required this.longGone,
    required this.onTap,
    required this.onLongPress,
  });

  final List<CustomerStat> boughtOnce;
  final List<CustomerStat> longGone;
  final ValueChanged<CustomerStat> onTap;
  final ValueChanged<CustomerStat> onLongPress;

  @override
  State<_BuyerLists> createState() => _BuyerListsState();
}

class _BuyerListsState extends State<_BuyerLists> {
  bool _showLongGone = false;
  int _visible = 10;

  @override
  Widget build(BuildContext context) {
    final rows = _showLongGone ? widget.longGone : widget.boughtOnce;
    final shown = rows.take(_visible).toList();
    final remaining = rows.length - shown.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: AppSpace.block,
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFEBEEF3),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                _ListTab(
                  label: 'Bought once',
                  count: widget.boughtOnce.length,
                  selected: !_showLongGone,
                  onTap: () => setState(() {
                    _showLongGone = false;
                    _visible = 10;
                  }),
                ),
                _ListTab(
                  label: 'Long gone',
                  count: widget.longGone.length,
                  selected: _showLongGone,
                  onTap: () => setState(() {
                    _showLongGone = true;
                    _visible = 10;
                  }),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpace.tight),
        Padding(
          padding: AppSpace.block,
          child: Text(
            _showLongGone
                ? 'At least 2 transactions in the previous 90 days, never came back'
                : 'First purchase in 90 days, only one visit this month',
            style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
          ),
        ),
        const SizedBox(height: AppSpace.tight),
        Padding(
          padding: AppSpace.block,
          child: CardSurface(
            padding: EdgeInsets.zero,
            child: rows.isEmpty
                ? EmptyState(
                    icon: _showLongGone
                        ? Icons.history_toggle_off
                        : Icons.person_add_alt_1_outlined,
                    title: _showLongGone ? 'Nobody has stopped coming' : 'No new customers',
                    message: _showLongGone
                        ? 'Every regular buyer of the last 90 days has bought again.'
                        : 'Every customer this month either bought before or bought more than once.',
                  )
                : Column(
                    children: [
                      for (var i = 0; i < shown.length; i++) ...[
                        if (i > 0) const Divider(height: 1, indent: 16),
                        _BuyerRow(
                          stat: shown[i],
                          longGone: _showLongGone,
                          onTap: () => widget.onTap(shown[i]),
                          onLongPress: () => widget.onLongPress(shown[i]),
                        ),
                      ],
                    ],
                  ),
          ),
        ),
        if (remaining > 0)
          Padding(
            padding: EdgeInsets.fromLTRB(
                AppSpace.section, AppSpace.tight, AppSpace.section, 0),
            child: TextButton(
              onPressed: () => setState(() => _visible += 10),
              child: Text('Show more (${remaining > 10 ? 10 : remaining} of $remaining)'),
            ),
          ),
      ],
    );
  }
}

class _ListTab extends StatelessWidget {
  const _ListTab({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: kTouchTarget - 14),
          padding: const EdgeInsets.symmetric(vertical: AppSpace.tight),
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
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: selected ? AppColors.brandSoft : AppColors.bg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: selected ? AppColors.brand : AppColors.muted,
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

class _BuyerRow extends StatelessWidget {
  const _BuyerRow({
    required this.stat,
    required this.longGone,
    required this.onTap,
    required this.onLongPress,
  });

  final CustomerStat stat;
  final bool longGone;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  /// "last time 12 Nov 2026" Ã¢â‚¬â€ what the long-gone table says under the name.
  String get _lastTime {
    final days = DateTime.now().difference(stat.lastAt).inDays;
    if (days < 14) return 'last time last week - ${formatDate(stat.lastAt)}';
    if (days < 31) {
      return 'last time ${(days / 7).floor()} weeks ago - ${formatDate(stat.lastAt)}';
    }
    return 'last time ${formatDate(stat.lastAt)}';
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: kTouchTarget),
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.card, vertical: AppSpace.tight),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      stat.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      longGone
                          ? _lastTime
                          : 'first buy ${formatDate(stat.lastAt)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              Text(
                money(stat.total),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded, size: 15, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// customer sheet
// =============================================================================

/// Details for one customer: totals, renaming, calling and the full history.
class CustomerSheet extends StatefulWidget {
  const CustomerSheet({
    super.key,
    required this.state,
    required this.names,
    required this.number,
  });

  final AppState state;
  final CustomerNames names;
  final String number;

  @override
  State<CustomerSheet> createState() => _CustomerSheetState();
}

class _CustomerSheetState extends State<CustomerSheet> {
  /// History starts at 10 and grows by 10.
  int _visible = 10;

  List<CustomerEntry> get _history => widget.state.historyFor(widget.number);

  double get _gross => _history.fold<double>(0, (sum, e) => sum + e.sale.amount);

  double get _reversed =>
      _history.fold<double>(0, (sum, e) => sum + e.reversalAmount);

  Future<void> _call() async {
    final uri = Uri(scheme: 'tel', path: widget.number);
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.platformDefault);
      if (!ok) throw Exception('no dialer');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open the dialer for ${widget.number}')),
      );
    }
  }

  Future<void> _rename() async {
    final saved = await promptCustomerName(
      context: context,
      number: widget.number,
      current: widget.names.nameFor(widget.number) ?? '',
    );
    if (saved == null) return;
    await widget.names.setName(widget.number, saved);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, controller) {
        final history = _history;
        final shown = history.take(_visible).toList();
        final remaining = history.length - shown.length;
        final name = widget.names.nameFor(widget.number);

        return Container(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(AppSpace.section, 10, 20, 24),
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: AppColors.line,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name?.isNotEmpty == true ? name! : widget.number,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (name?.isNotEmpty == true)
                          Text(
                            widget.number,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.muted),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Call',
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.brandSoft,
                      foregroundColor: AppColors.brand,
                    ),
                    onPressed: widget.number.isEmpty ? null : _call,
                    icon: const Icon(Icons.call_rounded, size: 19),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'Name this customer',
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.bg,
                      foregroundColor: AppColors.ink,
                    ),
                    onPressed: _rename,
                    icon: const Icon(Icons.edit_rounded, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // ------------------------------------------------- numbers
              Row(
                children: [
                  Expanded(
                    child: _Metric(
                      label: 'NET SALES',
                      value: money(_gross - _reversed),
                      color: AppColors.green,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _Metric(
                      label: 'SALES',
                      value: '${history.length}',
                      color: AppColors.violet,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _Metric(
                      label: 'REVERSALS',
                      value: _reversed == 0 ? 'Ã¢â‚¬â€' : '-${money(_reversed)}',
                      color: _reversed == 0 ? AppColors.muted : AppColors.brand,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              const Text('All transactions',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              if (history.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text('No transactions for this customer.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                )
              else
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.bg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      for (var i = 0; i < shown.length; i++) ...[
                        if (i > 0) const Divider(height: 1, indent: 14),
                        _EntryRow(entry: shown[i]),
                      ],
                    ],
                  ),
                ),
              if (remaining > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: TextButton(
                    onPressed: () => setState(() => _visible += 10),
                    child: Text('Show more (${remaining > 10 ? 10 : remaining} of $remaining)'),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: AppSpace.cardPadding,
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.label),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.entry});

  final CustomerEntry entry;

  @override
  Widget build(BuildContext context) {
    final reversed = entry.isReversed;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.section, 10, 14, 10),
      child: Row(
        children: [
          Icon(
            reversed ? Icons.undo_rounded : Icons.check_rounded,
            size: 16,
            color: reversed ? AppColors.brand : AppColors.green,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${formatDate(entry.sale.occurredAt)} · '
                  '${formatTime(entry.sale.occurredAt)}',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                if (reversed)
                  const Text(
                    'Reversed Ã¢â‚¬â€ credit returned',
                    style: TextStyle(fontSize: 10.5, color: AppColors.brand),
                  )
                else if (entry.sale.transactionId.isNotEmpty)
                  Text(
                    entry.sale.transactionId,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, color: AppColors.muted),
                  ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${reversed ? '' : '+'}${money(entry.net)}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: reversed ? AppColors.brand : AppColors.green,
                ),
              ),
              if (reversed)
                Text(
                  money(entry.sale.amount),
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.muted,
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// list pieces
// =============================================================================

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
      padding: AppSpace.cardPadding,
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
    required this.onTap,
    required this.onLongPress,
  });

  final int rank;
  final CustomerStat stat;
  final bool frequent;
  final double share;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final color = frequent ? AppColors.violet : AppColors.brand;
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: kTouchTarget + 24),
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.card, vertical: AppSpace.tight),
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            stat.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (stat.hasName)
                          Text(
                            stat.number,
                            style: const TextStyle(
                                fontSize: 10.5, color: AppColors.muted),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${stat.count} sale${stat.count == 1 ? '' : 's'} - '
                      'avg ${money(stat.average)}'
                      '${stat.reversedCount > 0 ? ' - ${stat.reversedCount} reversed' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
              const SizedBox(width: AppSpace.tight),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    money(stat.total),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Icon(Icons.chevron_right_rounded,
                      size: 16, color: AppColors.muted),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}



