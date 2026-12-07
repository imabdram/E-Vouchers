import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../spacing.dart';
import '../state.dart';
import '../vouchers.dart';
import '../widgets.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.state});

  final AppState state;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

enum _Range { today, month, all }

class _HistoryScreenState extends State<HistoryScreen> {
  _Range _range = _Range.all;

  List<Voucher> get _filtered {
    final now = DateTime.now();
    return widget.state.vouchers.where((v) {
      if (_range == _Range.today && !sameDay(v.receivedAt, now)) return false;
      if (_range == _Range.month &&
          (v.receivedAt.year != now.year || v.receivedAt.month != now.month)) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final all = _filtered;
    final total = all.fold<double>(0, (sum, v) => sum + v.amount);

    return Column(
      children: [
        const PageHeader(
          eyebrow: 'History',
          title: 'All transactions',
          subtitle: 'Every received e-voucher',
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _RangeChip(
                  label: 'Today',
                  selected: _range == _Range.today,
                  onTap: () => setState(() => _range = _Range.today),
                ),
                const SizedBox(width: 6),
                _RangeChip(
                  label: 'This month',
                  selected: _range == _Range.month,
                  onTap: () => setState(() => _range = _Range.month),
                ),
                const SizedBox(width: 6),
                _RangeChip(
                  label: 'All time',
                  selected: _range == _Range.all,
                  onTap: () => setState(() => _range = _Range.all),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
          child: Row(
            children: [
              Text(
                '${all.length} voucher${all.length == 1 ? '' : 's'}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const Spacer(),
              Text(
                money(total),
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.brand,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: all.isEmpty
              ? const EmptyState(
                  icon: Icons.inbox_outlined,
                  title: 'No vouchers in this range',
                  message:
                      'Refresh the dashboard to read the 913 inbox again, or '
                      'import an operator statement from Settings.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(AppSpace.section, 4, 20, 28),
                  itemCount: all.length,
                  itemBuilder: (context, index) {
                    final voucher = all[index];
                    final showHeader = index == 0 ||
                        !sameDay(all[index - 1].receivedAt, voucher.receivedAt);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (showHeader)
                          Padding(
                            padding: EdgeInsets.only(
                              top: index == 0 ? 2 : 18,
                              bottom: 6,
                              left: 2,
                            ),
                            child: Row(
                              children: [
                                Text(
                                  dayLabel(voucher.receivedAt).toUpperCase(),
                                  style: AppText.label,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Container(height: 1, color: AppColors.line),
                                ),
                              ],
                            ),
                          ),
                        Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          child: VoucherRow(
                            voucher: voucher,
                            onTap: () => _showDetail(context, voucher),
                          ),
                        ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _showDetail(BuildContext context, Voucher voucher) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.fromLTRB(AppSpace.section, AppSpace.card, AppSpace.section, AppSpace.section),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: AppColors.line,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: AppColors.brandSoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Text(
                    'Y',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.brand,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'You',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                ),
                Text(
                  '+${money(voucher.amount)}',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.green,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            _DetailLine(
              icon: Icons.event_outlined,
              label: 'Received',
              value: '${formatDate(voucher.receivedAt)} at '
                  '${formatTime(voucher.receivedAt)}',
            ),
            _DetailLine(
              icon: Icons.inbox_outlined,
              label: 'Source',
              value: voucher.isImported ? 'Imported statement' : '913 SMS',
            ),
            _DetailLine(
              icon: Icons.tag_rounded,
              label: 'Reference',
              value: voucher.transactionId.isNotEmpty
                  ? voucher.transactionId
                  : voucher.messageId,
            ),
          ],
        ),
      ),
    );
  }
}

class _RangeChip extends StatelessWidget {
  const _RangeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.ink : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.ink : AppColors.line,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.muted,
          ),
        ),
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Icon(icon, size: 17, color: AppColors.muted),
          const SizedBox(width: 10),
          Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
