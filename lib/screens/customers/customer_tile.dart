import 'package:flutter/material.dart';

import '../../app_theme.dart';
import '../../spacing.dart';
import '../../vouchers.dart';
import '../../widgets.dart';

/// One customer in a list: a rank badge, who they are, what they bought, and
/// the net amount, tall enough to tap one-handed.
///
/// Ranking views pass a [rank] and a [share]; the New / Long gone views pass
/// neither, so they get a quiet initial instead of a rank.
class CustomerTile extends StatelessWidget {
  const CustomerTile({
    super.key,
    required this.stat,
    required this.moneyText,
    required this.subtitle,
    required this.onTap,
    required this.onLongPress,
    this.rank,
    this.share,
    this.shareLabel,
    this.badge,
  });

  final CustomerStat stat;

  /// Formatted net amount, already styled by the caller's locale helper.
  final String moneyText;

  /// Second line: "3 sales · avg $2.00", or "First buy 2 Dec 2026".
  final String subtitle;

  final VoidCallback onTap;
  final VoidCallback onLongPress;

  /// 1-based position in the list. Every list is numbered.
  final int? rank;

  /// 0..1 share of the top customer, drawn as a thin bar under the name.
  final double? share;
  final String? shareLabel;

  /// "Refunded" and similar markers.
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final isTop = rank != null && rank! <= 3;
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.card, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _Badge(rank: rank ?? 1, isTop: isTop),
                const SizedBox(width: 12),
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
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                          if (badge != null) Pill(text: badge!, color: AppColors.brand),
                        ],
                      ),
                      // Only show the number under a name: when the customer is
                      // unnamed the name line already is the number.
                      if (stat.hasName)
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Text(
                            stat.number,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                      if (share != null) ...[
                        const SizedBox(height: 7),
                        _ShareBar(value: share!.clamp(0, 1), label: shareLabel),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      moneyText,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: stat.total < 0 ? AppColors.brand : AppColors.ink,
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
      ),
    );
  }
}

/// Position badge for every list, ranking or not.
///
/// New and Long Gone used to fall back to the customer's initial, and since
/// every number starts with 7 the whole list read "7" - useless. They now get
/// the same numbered position as the rankings.
class _Badge extends StatelessWidget {
  const _Badge({required this.rank, required this.isTop});

  final int rank;
  final bool isTop;

  @override
  Widget build(BuildContext context) {
    final background = isTop ? AppColors.goldSoft : AppColors.bg;
    final foreground = isTop ? AppColors.gold : AppColors.inkSoft;

    return Semantics(
      label: 'Number $rank',
      excludeSemantics: true,
      child: Container(
        width: 38,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: isTop ? AppColors.gold.withValues(alpha: .35) : AppColors.line,
          ),
        ),
        child: Text(
          'Nº $rank',
          maxLines: 1,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: foreground,
          ),
        ),
      ),
    );
  }
}

/// A hairline bar that shows how this customer compares with the top one.
class _ShareBar extends StatelessWidget {
  const _ShareBar({required this.value, this.label});

  final double value;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final percent = (value * 100).round();
    return Semantics(
      label: label ?? '$percent percent of the top customer',
      child: ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: value,
            minHeight: 4,
            backgroundColor: AppColors.line,
            valueColor: const AlwaysStoppedAnimation<Color>(AppColors.brand),
          ),
        ),
      ),
    );
  }
}
