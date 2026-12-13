import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'spacing.dart';
import 'vouchers.dart';

const List<String> monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const List<String> shortMonthNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const List<String> weekdayNames = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

String monthLabel(int month) => monthNames[month - 1];

String shortMonth(int month) => shortMonthNames[month - 1];

String formatTime(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

String formatDate(DateTime t) =>
    '${t.day} ${shortMonth(t.month)} ${t.year}';

String formatDayMonth(DateTime t) => '${t.day} ${shortMonth(t.month)}';

String dayLabel(DateTime day) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(day.year, day.month, day.day);
  final diff = today.difference(target).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return '${weekdayNames[day.weekday - 1]}, ${formatDate(day)}';
}

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String eyebrow;
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(eyebrow.toUpperCase(), style: AppText.label),
                const SizedBox(height: 6),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 27,
                    height: 1.05,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    color: AppColors.ink,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 6),
                  Text(subtitle!, style: AppText.caption),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.caption,
    this.actionLabel,
    this.onAction,
    this.padding = const EdgeInsets.fromLTRB(20, 0, 20, 10),
  });

  final String title;
  final String? caption;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.sectionTitle),
                if (caption != null) ...[
                  const SizedBox(height: 3),
                  Text(caption!, style: AppText.caption),
                ],
              ],
            ),
          ),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.brand,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                actionLabel!,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ),
    );
  }
}

// =============================================================================
// loading skeletons
// =============================================================================

/// A grey block in the shape of content that has not arrived yet.
///
/// The whole skeleton breathes together because [Shimmer] drives it through an
/// inherited animation, so a screen of placeholders reads as "loading" instead
/// of as a set of broken boxes.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 8,
    this.circle = false,
  });

  final double? width;
  final double height;
  final double radius;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    final t = Shimmer.of(context);
    final base = AppColors.line;
    return Opacity(
      opacity: t == null ? 1 : 0.55 + 0.45 * t,
      child: Container(
        width: circle ? height : width,
        height: height,
        decoration: BoxDecoration(
          color: base,
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circle ? null : BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

/// Drives the pulse for every [SkeletonBox] below it.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  /// 0 → 1 → 0 pulse, or null outside a [Shimmer].
  static double? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ShimmerScope>()?.value;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) =>
          _ShimmerScope(value: _controller.value, child: child!),
      child: widget.child,
    );
  }
}

class _ShimmerScope extends InheritedWidget {
  const _ShimmerScope({required this.value, required super.child});

  final double value;

  @override
  bool updateShouldNotify(_ShimmerScope oldWidget) => oldWidget.value != value;
}

/// A card-shaped placeholder: title line, a big number, a caption.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key, this.height = 120});

  final double height;

  @override
  Widget build(BuildContext context) {
    return CardSurface(
      child: SizedBox(
        height: height,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SkeletonBox(width: 44, height: 44, radius: 12),
            const Spacer(),
            const SkeletonBox(width: 110, height: 22, radius: 6),
            const SizedBox(height: 8),
            const SkeletonBox(width: 70, height: 11, radius: 4),
          ],
        ),
      ),
    );
  }
}

/// A list-row placeholder.
class SkeletonRow extends StatelessWidget {
  const SkeletonRow({super.key, this.subtitle = true});

  final bool subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          const SkeletonBox(height: 34, width: 34, radius: 10),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SkeletonBox(width: 130, height: 12, radius: 4),
                if (subtitle) ...[
                  const SizedBox(height: 6),
                  const SkeletonBox(width: 80, height: 9, radius: 4),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          const SkeletonBox(width: 46, height: 14, radius: 4),
        ],
      ),
    );
  }
}

class CardSurface extends StatelessWidget {  const CardSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = AppColors.surface,
    this.radius = 20,
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? content
          : InkWell(onTap: onTap, child: content),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.text,
    required this.color,
    this.background,
    this.icon,
  });

  final String text;
  final Color color;
  final Color? background;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
      decoration: BoxDecoration(
        color: background ?? color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
              letterSpacing: .2,
            ),
          ),
        ],
      ),
    );
  }
}

/// One sender in the monthly report: the name written inside the SMS, how many
/// vouchers they sent and how much that came to.
class SenderRow extends StatelessWidget {
  const SenderRow({
    super.key,
    required this.stat,
    required this.monthTotal,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 12),
  });

  final SenderStat stat;
  final double monthTotal;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final share = monthTotal == 0 ? 0.0 : stat.total / monthTotal;
    final percent = (share * 100).round();
    final color = avatarColor(stat.key);

    return Padding(
      padding: padding,
      child: Row(
        children: [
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
          const SizedBox(width: 11),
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
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        stat.number,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${stat.count} voucher${stat.count == 1 ? '' : 's'}',
                      maxLines: 1,
                      style: AppText.caption,
                    ),
                  ],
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
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                money(stat.total),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '$percent%',
                style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

const List<Color> _avatarColors = [
  Color(0xFFE11929),
  Color(0xFF0E8A62),
  Color(0xFF5B53C8),
  Color(0xFFB57A14),
  Color(0xFF1D6FB8),
  Color(0xFFA0456B),
  Color(0xFF3D7A5C),
  Color(0xFF8A5A2B),
];

Color avatarColor(String key) {
  if (key.isEmpty) return _avatarColors[0];
  var hash = 0;
  for (final code in key.codeUnits) {
    hash = (hash * 31 + code) & 0x7fffffff;
  }
  return _avatarColors[hash % _avatarColors.length];
}

class VoucherRow extends StatelessWidget {
  const VoucherRow({
    super.key,
    required this.voucher,
    this.showDate = false,
    this.onTap,
  });

  final Voucher voucher;
  final bool showDate;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final subtitle =
        showDate ? '${formatDate(voucher.receivedAt)} - ${formatTime(voucher.receivedAt)}'
            : formatTime(voucher.receivedAt);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: voucher.isImported ? AppColors.violetSoft : AppColors.brandSoft,
                shape: BoxShape.circle,
              ),
              child: Text(
                'Y',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: voucher.isImported ? AppColors.violet : AppColors.brand,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'You',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      if (voucher.isImported) ...[
                        const SizedBox(width: 6),
                        Pill(
                          text: 'IMPORTED',
                          color: AppColors.violet,
                          background: AppColors.violetSoft,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: AppText.caption),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '+${money(voucher.amount)}',
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: AppColors.green,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.caption,
    required this.icon,
    required this.color,
    this.background,
  });

  final String label;
  final String value;
  final String caption;
  final IconData icon;
  final Color color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background ?? AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: AppColors.inkSoft,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

/// A labelled figure with a count, used to keep **E-vouchers** and **Airtime
/// sales** side by side without the two ever being confused.
///
/// The tint is only decoration: the icon, the full label and the caption carry
/// the meaning, so the tile still reads when colour is unavailable.
class MetricTile extends StatelessWidget {
  const MetricTile({
    super.key,
    required this.label,
    required this.value,
    required this.caption,
    required this.icon,
    required this.color,
    this.semanticsLabel,
  });

  final String label;
  final String value;
  final String caption;
  final IconData icon;
  final Color color;

  /// Read out instead of the parts, e.g. "Sales today, $42.50, 7 sales".
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticsLabel ?? '$label, $value, $caption',
      container: true,
      excludeSemantics: true,
      child: Container(
        padding: AppSpace.cardPadding,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 15, color: color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.inkSoft,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 20,
                height: 1,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              caption,
              maxLines: 2,
              style: const TextStyle(fontSize: 12, height: 1.25, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.padding = const EdgeInsets.all(28),
  });

  final IconData icon;
  final String title;
  final String message;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.brandSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.brand, size: 24),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 5),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.4),
          ),
        ],
      ),
    );
  }
}

/// A month of daily earnings. Tapping a bar selects that day.
class DailyBarChart extends StatelessWidget {
  const DailyBarChart({
    super.key,
    required this.report,
    required this.selectedDay,
    required this.onSelect,
    this.height = 170,
  });

  final MonthReport report;
  final int selectedDay;
  final ValueChanged<int> onSelect;
  final double height;

  @override
  Widget build(BuildContext context) {
    final family = Theme.of(context).textTheme.bodySmall?.fontFamily;
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final slot = constraints.maxWidth / report.days;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) {
              final day = (details.localPosition.dx / slot).floor() + 1;
              if (day >= 1 && day <= report.days) onSelect(day);
            },
            child: CustomPaint(
              size: Size.infinite,
              painter: _DailyBarsPainter(
                report: report,
                today: report.year == DateTime.now().year &&
                        report.month == DateTime.now().month
                    ? DateTime.now().day
                    : -1,
                selected: selectedDay,
                fontFamily: family,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DailyBarsPainter extends CustomPainter {
  _DailyBarsPainter({
    required this.report,
    required this.today,
    required this.selected,
    this.fontFamily,
  });

  final MonthReport report;
  final int today;
  final int selected;
  final String? fontFamily;

  @override
  void paint(Canvas canvas, Size size) {
    const labelSpace = 22.0;
    final plotHeight = math.max(0.0, size.height - labelSpace);
    final slot = size.width / report.days;
    final barWidth = math.max(2.5, slot * 0.56);
    final maxValue = report.byDay.values
        .fold<double>(0, (value, next) => next > value ? next : value);

    final grid = Paint()
      ..color = AppColors.line
      ..strokeWidth = 1;

    for (final frac in [0.0, .5, 1.0]) {
      final y = plotHeight - plotHeight * frac;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    for (var day = 1; day <= report.days; day++) {
      final value = report.byDay[day] ?? 0;
      final left = (day - 1) * slot + (slot - barWidth) / 2;
      final isToday = day == today;

      // A soft column behind the selected day, instead of a hard outline that
      // reads like a scrollbar.
      if (day == selected) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB((day - 1) * slot + 1, 0, day * slot - 1, plotHeight),
            const Radius.circular(8),
          ),
          Paint()..color = AppColors.brand.withValues(alpha: .07),
        );
      }

      if (value <= 0) {
        canvas.drawLine(
          Offset(left, plotHeight - 2),
          Offset(left + barWidth, plotHeight - 2),
          Paint()
            ..color = const Color(0xFFEDF0F4)
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round,
        );
      } else {
        final h = maxValue == 0
            ? 0.0
            : math.max(4.0, (value / maxValue) * (plotHeight - 8));
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(left, plotHeight - h, barWidth, h),
            const Radius.circular(4),
          ),
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: isToday
                  ? [AppColors.brand, const Color(0xFFF26A76)]
                  : [const Color(0xFFF0A6AB), const Color(0xFFF7C3C7)],
            ).createShader(Rect.fromLTWH(left, plotHeight - h, barWidth, h)),
        );
      }

      if (day == 1 || day % 5 == 0 || isToday || day == selected) {
        final painter = TextPainter(
          text: TextSpan(
            text: '$day',
            style: TextStyle(
              fontSize: 9,
              fontFamily: fontFamily,
              color: isToday || day == selected ? AppColors.brand : AppColors.muted,
              fontWeight:
                  isToday || day == selected ? FontWeight.w800 : FontWeight.w400,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        painter.paint(
          canvas,
          Offset(left + barWidth / 2 - painter.width / 2, plotHeight + 6),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DailyBarsPainter old) =>
      old.today != today ||
      old.selected != selected ||
      old.fontFamily != fontFamily ||
      old.report != report;
}
