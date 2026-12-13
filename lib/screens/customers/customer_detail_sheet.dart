import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_theme.dart';
import '../../customer_name_prompt.dart';
import '../../customer_names.dart';
import '../../spacing.dart';
import '../../state.dart';
import '../../vouchers.dart';
import '../../widgets.dart';

/// Everything about one customer: what they bought, a way to call them, a way
/// to name them, and the full history with reversals marked.
class CustomerDetailSheet extends StatefulWidget {
  const CustomerDetailSheet({
    super.key,
    required this.state,
    required this.names,
    required this.number,
  });

  final AppState state;
  final CustomerNames names;
  final String number;

  @override
  State<CustomerDetailSheet> createState() => _CustomerDetailSheetState();
}

class _CustomerDetailSheetState extends State<CustomerDetailSheet> {
  /// History is shown in pages of 10 through a builder, so a customer with
  /// hundreds of transactions costs nothing until it is scrolled.
  int _visible = 10;

  List<CustomerEntry> get _history => widget.state.historyFor(widget.number);

  double get _net => _history.fold<double>(0, (sum, e) => sum + e.net);

  double get _reversed =>
      _history.fold<double>(0, (sum, e) => sum + e.reversalAmount);

  int get _reversalCount =>
      _history.where((e) => e.isReversed).length;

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
    final history = _history;
    final shown = history.take(_visible).toList();
    final remaining = history.length - shown.length;
    final name = widget.names.nameFor(widget.number);

    return DraggableScrollableSheet(
      initialChildSize: 0.8,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, controller) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: ListView.builder(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(
                AppSpace.section, 10, AppSpace.section, AppSpace.section),
            // Header + summary + actions + section title, then the history.
            itemCount: 5 + shown.length + (remaining > 0 ? 1 : 0),
            itemBuilder: (context, index) {
              if (index == 0) return const _Grabber();
              if (index == 1) {
                return _Header(
                  number: widget.number,
                  name: name,
                  onRename: _rename,
                  onCall: widget.number.isEmpty ? null : _call,
                );
              }
              if (index == 2) {
                return Padding(
                  padding: const EdgeInsets.only(top: AppSpace.card),
                  child: _Totals(
                    net: _net,
                    sales: history.length,
                    reversed: _reversed,
                    reversalCount: _reversalCount,
                  ),
                );
              }
              if (index == 3) return const SizedBox(height: AppSpace.card);
              if (index == 4) {
                return const Text(
                  'Transactions',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                );
              }
              final entryIndex = index - 5;
              if (entryIndex < shown.length) {
                final entry = shown[entryIndex];
                return Container(
                  margin: EdgeInsets.only(top: entryIndex == 0 ? 10 : 8),
                  decoration: BoxDecoration(
                    color: entry.isReversed ? AppColors.brandSoft : AppColors.bg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: _EntryRow(entry: entry),
                );
              }
              return Center(
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpace.tight),
                  child: TextButton(
                    onPressed: () => setState(() => _visible += 10),
                    child: Text('Show more (${remaining > 10 ? 10 : remaining} of $remaining)'),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _Grabber extends StatelessWidget {
  const _Grabber();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 38,
        height: 4,
        margin: const EdgeInsets.only(bottom: AppSpace.card),
        decoration: BoxDecoration(
          color: AppColors.line,
          borderRadius: BorderRadius.circular(99),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.number,
    required this.name,
    required this.onRename,
    required this.onCall,
  });

  final String number;
  final String? name;
  final VoidCallback onRename;
  final VoidCallback? onCall;

  @override
  Widget build(BuildContext context) {
    final hasName = name != null && name!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          hasName ? name! : (number.isEmpty ? 'Unknown customer' : number),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        if (hasName) ...[
          const SizedBox(height: 2),
          Text(number, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
        ],
        const SizedBox(height: AppSpace.card),
        // Rename and Call are the two things you open this sheet to do, so they
        // are full-width buttons rather than small icons.
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onCall,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(kTouchTarget),
                  foregroundColor: AppColors.ink,
                  side: const BorderSide(color: AppColors.line),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.call_rounded, size: 18),
                label: const Text('Call'),
              ),
            ),
            const SizedBox(width: AppSpace.tight),
            Expanded(
              child: FilledButton.icon(
                onPressed: onRename,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.ink,
                  minimumSize: const Size.fromHeight(kTouchTarget),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: Icon(hasName ? Icons.edit_rounded : Icons.person_add_alt_1,
                    size: 18),
                label: Text(hasName ? 'Rename' : 'Add name'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({
    required this.net,
    required this.sales,
    required this.reversed,
    required this.reversalCount,
  });

  final double net;
  final int sales;
  final double reversed;
  final int reversalCount;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _Box(label: 'NET SALES', value: money(net), color: AppColors.green)),
        const SizedBox(width: AppSpace.tight),
        Expanded(child: _Box(label: 'SALES', value: '$sales', color: AppColors.violet)),
        const SizedBox(width: AppSpace.tight),
        Expanded(
          child: _Box(
            label: 'REVERSALS',
            value: reversalCount == 0 ? 'None' : '-${money(reversed)}',
            color: reversalCount == 0 ? AppColors.muted : AppColors.brand,
          ),
        ),
      ],
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              letterSpacing: .6,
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
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: color,
              ),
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Icon(
            reversed ? Icons.undo_rounded : Icons.check_circle_outline_rounded,
            size: 18,
            color: reversed ? AppColors.brand : AppColors.green,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${formatDate(entry.sale.occurredAt)} · ${formatTime(entry.sale.occurredAt)}',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                if (reversed)
                  const Text(
                    'Reversed',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.brand,
                    ),
                  )
                else if (entry.sale.transactionId.isNotEmpty)
                  Text(
                    entry.sale.transactionId,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                money(entry.net),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: reversed ? AppColors.brand : AppColors.ink,
                ),
              ),
              if (reversed)
                Text(
                  money(entry.sale.amount),
                  style: const TextStyle(
                    fontSize: 12,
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
