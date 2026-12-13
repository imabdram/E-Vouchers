import 'package:flutter/material.dart';

import '../../app_theme.dart';
import '../../customer_name_prompt.dart';
import '../../customer_names.dart';
import '../../spacing.dart';
import '../../state.dart';
import '../../vouchers.dart';
import '../../widgets.dart';
import 'customer_detail_sheet.dart';
import 'customer_summary_card.dart';
import 'customer_tile.dart';

/// The four views. One flat selector, no nested tab bars.
enum CustomerView { topPayers, mostFrequent, newCustomers, longGone }

extension CustomerViewText on CustomerView {
  String get label => switch (this) {
        CustomerView.topPayers => 'Top\nPayers',
        CustomerView.mostFrequent => 'Most\nFrequent',
        CustomerView.newCustomers => 'New',
        CustomerView.longGone => 'Long\nGone',
      };

  /// The label without the line break, for semantics and tests.
  String get spokenLabel => label.replaceAll('\n', ' ');

  bool get isRanking =>
      this == CustomerView.topPayers || this == CustomerView.mostFrequent;

  /// The one-line rule shown under New and Long Gone.
  String? get helper => switch (this) {
        CustomerView.newCustomers =>
          'Bought once this month, and not in the 90 days before',
        CustomerView.longGone =>
          'Bought twice or more before, then bought once this month and stopped',
        _ => null,
      };
}

/// Customers, rebuilt from the sale messages on this phone.
///
/// Layout, top to bottom: the month, the search box, one row of four views,
/// then the list. The month summary belongs to the two ranking views only.
class CustomersScreen extends StatefulWidget {
  const CustomersScreen({
    super.key,
    required this.state,
    required this.names,
    this.initialView,
  });

  final AppState state;
  final CustomerNames names;

  /// Landing view; the seller can switch with the selector.
  final CustomerView? initialView;

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  late DateTime _month;
  late CustomerView _view = widget.initialView ?? CustomerView.topPayers;

  /// Search lives in its own box. The list reads its text; the box rebuilds
  /// alone, so typing never recomputes the report.
  final _search = TextEditingController();

  final _scroll = ScrollController();

  /// Rows rendered so far. The list is built lazily, so a large account costs
  /// nothing beyond the first page.
  int _rendered = 40;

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
    _scroll.dispose();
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
      _rendered = 40;
    });
  }

  void _selectView(CustomerView view) {
    setState(() {
      _view = view;
      _rendered = 40;
    });
  }

  /// Search is applied in exactly one place, so the counts on the selector and
  /// the rows below it can never disagree.
  List<CustomerStat> _searched(List<CustomerStat> rows) {
    final q = _search.text.trim();
    if (q.isEmpty) return rows;
    return rows
        .where((c) => customerMatches(q, number: c.number, name: c.name))
        .toList();
  }

  List<CustomerStat> _rowsFor(CustomerReport report) => _searched(
        switch (_view) {
          CustomerView.topPayers => report.byAmount,
          CustomerView.mostFrequent => report.byFrequency,
          CustomerView.newCustomers => report.boughtOnce,
          CustomerView.longGone => report.longGone,
        },
      );

  Future<void> _showMore() async {
    setState(() => _rendered += 40);
    await WidgetsBinding.instance.endOfFrame;
    if (!_scroll.hasClients) return;
    await _scroll.animateTo(
      _scroll.position.maxScrollExtent,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.state.loading && widget.state.sales.isEmpty) {
      return const CustomersSkeleton();
    }
    // The data, the names and the search text all change what is shown.
    return AnimatedBuilder(
      animation: Listenable.merge([widget.state, widget.names, _search]),
      builder: (context, _) {
        final report = widget.state.customerReportFor(
          _month.year,
          _month.month,
          names: widget.names.names,
        );
        final rows = _rowsFor(report);
        final limited = rows.take(_rendered).toList();
        final remaining = rows.length - limited.length;
        final searching = _search.text.trim().isNotEmpty;

        return RefreshIndicator(
          color: AppColors.brand,
          onRefresh: () => widget.state.refresh(),
          child: ListView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: AppSpace.section),
            children: [
              _header(report),
              if (rows.isEmpty)
                Padding(
                  padding: AppSpace.block,
                  child: CardSurface(
                    padding: EdgeInsets.zero,
                    child: EmptyState(
                      icon: searching
                          ? Icons.search_off_rounded
                          : Icons.people_outline_rounded,
                      title: searching
                          ? 'No customer matches'
                          : 'No sales in ${monthLabel(_month.month)}',
                      message: searching
                          ? 'Nothing found for "${_search.text.trim()}". '
                              'Try part of the number, with or without the '
                              'leading 0, or a saved name.'
                          : 'Customers appear once sale messages arrive from '
                              'the operator.',
                    ),
                  ),
                )
              else
                Padding(
                  padding: AppSpace.block,
                  child: CardSurface(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (var i = 0; i < limited.length; i++) ...[
                          if (i > 0) const Divider(height: 1, indent: 62),
                          _tile(limited[i], i, rows),
                        ],
                      ],
                    ),
                  ),
                ),
              if (remaining > 0)
                Padding(
                  padding: AppSpace.block,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.ink,
                      side: const BorderSide(color: AppColors.line),
                      minimumSize: const Size.fromHeight(kTouchTarget),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    onPressed: _showMore,
                    icon: const Icon(Icons.expand_more_rounded, size: 18),
                    label: Text(
                      'Show ${remaining > 40 ? 40 : remaining} more',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _header(CustomerReport report) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // A compact header: the month, the search and the views must all fit
        // above the fold on a small phone.
        const Padding(
          padding: EdgeInsets.fromLTRB(AppSpace.section, 8, AppSpace.section, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('CUSTOMERS', style: AppText.label),
              SizedBox(height: 4),
              Text(
                'Your customers',
                style: TextStyle(
                  fontSize: 24,
                  height: 1.05,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.card),
        Padding(
          padding: AppSpace.block,
          child: _MonthStepper(
            month: _month,
            isCurrent: _isCurrentMonth,
            onShift: _shiftMonth,
          ),
        ),
        const SizedBox(height: AppSpace.card),
        Padding(
          padding: AppSpace.block,
          child: _SearchField(controller: _search),
        ),
        const SizedBox(height: AppSpace.card),
        Padding(
          padding: AppSpace.block,
          child: ViewSelector(
            value: _view,
            newCount: _searched(report.boughtOnce).length,
            goneCount: _searched(report.longGone).length,
            onChanged: _selectView,
          ),
        ),
        if (_view.helper != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpace.section, AppSpace.tight, AppSpace.section, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline_rounded,
                    size: 16, color: AppColors.muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _view.helper!,
                    style: const TextStyle(
                        fontSize: 12, height: 1.35, color: AppColors.inkSoft),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: AppSpace.card),
        if (_view.isRanking) ...[
          Padding(
            padding: AppSpace.block,
            child: CustomerSummaryCard(report: report),
          ),
          const SizedBox(height: AppSpace.card),
        ],
      ],
    );
  }

  Widget _tile(CustomerStat stat, int index, List<CustomerStat> rows) {
    final ranking = _view.isRanking;
    final top = rows.first;
    final share = ranking
        ? (_view == CustomerView.mostFrequent
            ? (top.count == 0 ? 0.0 : stat.count / top.count)
            : (top.total == 0 ? 0.0 : stat.total / top.total))
        : null;

    final subtitle = switch (_view) {
      CustomerView.topPayers || CustomerView.mostFrequent =>
        '${stat.count} sale${stat.count == 1 ? '' : 's'} · '
            'avg ${money(stat.average)}',
      CustomerView.newCustomers => 'First buy ${formatDate(stat.lastAt)}',
      CustomerView.longGone => 'Last buy ${formatDate(stat.lastAt)}',
    };

    return CustomerTile(
      stat: stat,
      // Every list is numbered, so the position always comes from the index.
      rank: index + 1,
      moneyText: money(stat.total),
      subtitle: subtitle,
      share: share,
      shareLabel:
          ranking ? '${(share! * 100).round()} percent of the top customer' : null,
      onTap: () => _openCustomer(stat),
      onLongPress: () => _renameInline(stat),
    );
  }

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

  Future<void> _openCustomer(CustomerStat stat) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CustomerDetailSheet(
        state: widget.state,
        names: widget.names,
        number: stat.number,
      ),
    );
    if (mounted) setState(() {});
  }
}

// =============================================================================
// pieces
// =============================================================================

/// `‹ Dec 2026 ›` on its own full-width row.
class _MonthStepper extends StatelessWidget {
  const _MonthStepper({
    required this.month,
    required this.isCurrent,
    required this.onShift,
  });

  final DateTime month;
  final bool isCurrent;
  final ValueChanged<int> onShift;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => onShift(-1),
            tooltip: 'Previous month',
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
                Text(
                  isCurrent ? 'This month' : 'Past month',
                  style: TextStyle(
                    fontSize: 12,
                    color: isCurrent ? AppColors.brand : AppColors.muted,
                    fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: isCurrent ? null : () => onShift(1),
            tooltip: 'Next month',
            icon: const Icon(Icons.chevron_right_rounded),
            color: isCurrent ? AppColors.muted.withValues(alpha: .35) : AppColors.ink,
          ),
        ],
      ),
    );
  }
}

/// The search box on its own row.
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
        style: const TextStyle(fontSize: 15),
        decoration: InputDecoration(
          hintText: 'Search number or name',
          prefixIcon: const Icon(Icons.search_rounded, size: 22),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: controller.clear,
                ),
        ),
      ),
    );
  }
}

/// One flat row of four choices, with a count badge on the two list views.
class ViewSelector extends StatelessWidget {
  const ViewSelector({
    super.key,
    required this.value,
    required this.newCount,
    required this.goneCount,
    required this.onChanged,
  });

  final CustomerView value;
  final int newCount;
  final int goneCount;
  final ValueChanged<CustomerView> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEBEEF3),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          for (final view in CustomerView.values)
            Expanded(
              child: _Chip(
                label: view.label,
                count: switch (view) {
                  CustomerView.newCustomers => newCount,
                  CustomerView.longGone => goneCount,
                  _ => null,
                },
                selected: value == view,
                onTap: () => onChanged(view),
              ),
            ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      label: count == null ? label.replaceAll('\n', ' ') : '${label.replaceAll('\n', ' ')}, $count',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .07),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? AppColors.ink : AppColors.muted,
                ),
              ),
              if (count != null)
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: selected ? AppColors.brand : AppColors.muted,
                  ),
                ),
            ],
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
            child: const SkeletonBox(height: 48, radius: 14),
          ),
          const SizedBox(height: AppSpace.card),
          Padding(
            padding: AppSpace.block,
            child: const SkeletonBox(height: 58, radius: 16),
          ),
          const SizedBox(height: AppSpace.card),
          Padding(
            padding: AppSpace.block,
            child: const SkeletonBox(height: 110, radius: 20),
          ),
          const SizedBox(height: AppSpace.card),
          Padding(
            padding: AppSpace.block,
            child: CardSurface(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < 5; i++) ...[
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
