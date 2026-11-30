import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_theme.dart';
import '../goal.dart';
import '../vouchers.dart';
import '../widgets.dart';

const List<double> _presetGoals = [250, 500, 750, 1000, 1250, 1500];

/// Monthly goal bar shown under the Home card.
///
/// Shows how much of the target is collected, what is still missing, and the
/// amount needed per remaining day (including today) to finish the month on
/// target.
class GoalCard extends StatelessWidget {
  const GoalCard({
    super.key,
    required this.goal,
    required this.monthTotal,
    required this.monthLabelText,
  });

  final GoalController goal;
  final double monthTotal;
  final String monthLabelText;

  int get _daysLeft {
    final now = DateTime.now();
    final lastDay = DateTime(now.year, now.month + 1, 0).day;
    return lastDay - now.day + 1; // today counts as a day still available
  }

  Future<void> _edit(BuildContext context) async {
    final chosen = await showModalBottomSheet<double?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _GoalPicker(current: goal.target),
    );
    if (chosen == null) return;
    await goal.setTarget(chosen > 0 ? chosen : null);
  }

  @override
  Widget build(BuildContext context) {
    final target = goal.target;

    if (target == null) {
      return CardSurface(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.flag_rounded, color: AppColors.brand, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Set a monthly goal',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                ),
                TextButton(
                  onPressed: () => _edit(context),
                  style: TextButton.styleFrom(foregroundColor: AppColors.brand),
                  child: const Text('Set goal'),
                ),
              ],
            ),
            const SizedBox(height: 2),
            const Text(
              'Track how close you are to your monthly target.',
              style: TextStyle(fontSize: 11.5, color: AppColors.muted),
            ),
          ],
        ),
      );
    }

    final progress = target <= 0 ? 0.0 : (monthTotal / target).clamp(0.0, 1.0);
    final remaining = target - monthTotal;
    final reached = remaining <= 0;
    final perDay = reached ? 0.0 : remaining / _daysLeft;
    final percent = (progress * 100).round();

    return CardSurface(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.flag_rounded, color: AppColors.brand, size: 17),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  '$monthLabelText goal · ${money(target)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                '$percent%',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: reached ? AppColors.green : AppColors.brand,
                ),
              ),
              IconButton(
                tooltip: 'Change goal',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () => _edit(context),
                icon: const Icon(Icons.tune_rounded, size: 17, color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 12,
              backgroundColor: AppColors.line,
              valueColor: AlwaysStoppedAnimation<Color>(
                reached ? AppColors.green : AppColors.brand,
              ),
            ),
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Text(
                '${money(monthTotal)} of ${money(target)}',
                style: const TextStyle(fontSize: 11, color: AppColors.muted),
              ),
              const Spacer(),
              Text(
                reached ? 'Goal reached' : '${money(remaining)} to go',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: reached ? AppColors.green : AppColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.bg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Text(
              reached
                  ? 'You reached your goal this month.'
                  : _daysLeft == 1
                      ? '${money(perDay)} today to reach ${money(target)}'
                      : '${money(perDay)} per day for the next $_daysLeft days '
                          'to reach ${money(target)}',
              style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                fontWeight: FontWeight.w600,
                color: reached ? AppColors.green : AppColors.inkSoft,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalPicker extends StatefulWidget {
  const _GoalPicker({this.current});

  final double? current;

  @override
  State<_GoalPicker> createState() => _GoalPickerState();
}

class _GoalPickerState extends State<_GoalPicker> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.current == null ? '' : widget.current!.toStringAsFixed(0));
  bool _custom = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submitCustom() {
    final value = double.tryParse(_controller.text.replaceAll(',', '').trim());
    if (value == null || value <= 0) return;
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              margin: const EdgeInsets.only(bottom: 18),
              decoration: BoxDecoration(
                color: AppColors.line,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const Text(
            'Monthly goal',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 3),
          const Text(
            'Pick a target or enter your own amount.',
            style: TextStyle(fontSize: 12, color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final preset in _presetGoals)
                _Chip(
                  label: money(preset),
                  selected: !_custom && widget.current == preset,
                  onTap: () => Navigator.pop(context, preset),
                ),
              _Chip(
                label: 'Custom',
                selected: _custom,
                onTap: () => setState(() => _custom = true),
              ),
            ],
          ),
          if (_custom) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: const InputDecoration(
                prefixText: '\$ ',
                hintText: 'Amount',
              ),
              onSubmitted: (_) => _submitCustom(),
            ),
            const SizedBox(height: 12),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.brand,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _submitCustom,
              child: const Text('Save goal'),
            ),
          ],
          if (widget.current != null) ...[
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.pop(context, 0.0),
              style: TextButton.styleFrom(foregroundColor: AppColors.muted),
              child: const Text('Remove goal'),
            ),
          ],
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.ink : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? AppColors.ink : AppColors.line),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.ink,
          ),
        ),
      ),
    );
  }
}
