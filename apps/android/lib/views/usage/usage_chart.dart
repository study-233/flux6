import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/usage.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/percent_ring.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' show DateFormat;

class UsageRange {
  const UsageRange(this.period, this.first, {this.offset = 0});

  final UsagePeriod period;
  final DateTime first;
  final int offset;

  DateTime dateOfBar(int index) => period == UsagePeriod.day
      ? first
      : DateTime(first.year, first.month, first.day + index);
}

String usageRangeTitle(BuildContext context, UsageRange range) =>
    _usageRangeName(context, range) ?? usageRangeDates(context, range);

String? _usageRangeName(BuildContext context, UsageRange range) {
  final l = context.appLocalizations;
  return switch ((range.period, range.offset)) {
    (UsagePeriod.day, 0) => l.usageToday,
    (UsagePeriod.day, 1) => l.usageYesterday,
    (UsagePeriod.week, 0) => l.usageThisWeek,
    (UsagePeriod.week, 1) => l.usageLastWeek,
    (UsagePeriod.month, 0) => l.usageThisMonth,
    (UsagePeriod.month, 1) => l.usageLastMonth,
    _ => null,
  };
}

String _usageRangeAge(BuildContext context, UsageRange range) {
  final l = context.appLocalizations;
  return switch (range.period) {
    UsagePeriod.day || UsagePeriod.recent => l.daysAgo(range.offset),
    UsagePeriod.week => l.weeksAgo(range.offset),
    UsagePeriod.month => l.monthsAgo(range.offset),
  };
}

String usageRangeDates(BuildContext context, UsageRange range) {
  final locale = Localizations.localeOf(context).toString();
  final day = DateFormat.MMMd(locale);
  return switch (range.period) {
    UsagePeriod.day =>
      '${day.format(range.first)} '
          '${DateFormat.E(locale).format(range.first)}',
    UsagePeriod.week || UsagePeriod.recent =>
      '${day.format(range.first)} – ${day.format(range.dateOfBar(6))}',
    UsagePeriod.month => DateFormat.yMMM(locale).format(range.first),
  };
}

String usageBarName(BuildContext context, UsageRange range, int index) {
  final locale = Localizations.localeOf(context).toString();
  final date = range.dateOfBar(index);
  final day = DateFormat.MMMd(locale).format(date);
  return range.period == UsagePeriod.day
      ? '$day $index:00 – ${index + 1}:00'
      : '$day ${DateFormat.E(locale).format(date)}';
}

TextStyle _secondary(BuildContext context) => AppTextStyle.footnote
    .of(context)
    .toTabular
    .copyWith(color: context.colorScheme.onSurfaceVariant);

/// A card of figures, cornered as the grouped lists under it.
class UsageCard extends StatelessWidget {
  const UsageCard({super.key, required this.padding, required this.child});

  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: AppShape.all(AppCorner.listGroup),
      padding: padding,
      child: child,
    );
  }
}

class UsageFigures extends StatelessWidget {
  const UsageFigures({
    super.key,
    required this.sum,
    required this.onlyProxy,
    this.caption,
    this.style = AppTextStyle.largeTitle,
    this.ringSize = 76,
  });

  final UsageSlice sum;
  final bool onlyProxy;
  final String? caption;
  final AppTextStyle style;
  final double ringSize;

  @override
  Widget build(BuildContext context) {
    final shown = sum.shown(onlyProxy);
    final total = shown.speed.traffic;
    final secondary = _secondary(context);
    final caption = this.caption;
    return Row(
      spacing: 16,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              if (caption != null)
                Text(
                  caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: secondary,
                ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text.rich(
                  TextSpan(
                    text: total.value,
                    style: DashboardText.figure(context, style),
                    children: [
                      TextSpan(
                        text: ' ${total.unit}',
                        style: AppTextStyle.subheadline
                            .of(context)
                            .copyWith(
                              color: context.colorScheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                ),
              ),
              UsageDirections(shown),
            ],
          ),
        ),
        UsageRing(sum: sum, size: ringSize),
      ],
    );
  }
}

class UsageDirections extends StatelessWidget {
  const UsageDirections(this.shown, {super.key});

  final Traffic shown;

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final secondary = _secondary(context);
    return Wrap(
      spacing: 12,
      children: [
        for (final (glyph, label, value) in [
          (AppGlyphs.arrowDown, l.download, shown.down),
          (AppGlyphs.arrowUp, l.upload, shown.up),
        ])
          Semantics(
            label: label,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 3,
              children: [
                GlyphIcon(
                  glyph,
                  size: footnoteGlyphSize,
                  color: secondary.color,
                ),
                Flexible(
                  child: Text(
                    dashboardTraffic(value),
                    style: secondary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class UsageSplit extends StatelessWidget {
  const UsageSplit({super.key, required this.sum});

  final UsageSlice sum;

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    return Row(
      spacing: 10,
      children: [
        for (final (label, value, color) in [
          (l.usageProxy, sum.proxied, context.colorScheme.primary),
          (l.direct, sum.direct, DashboardColors.of(context).series2),
        ])
          Expanded(
            child: FigureCard(
              dot: color,
              label: label,
              figure: dashboardTraffic(value),
            ),
          ),
      ],
    );
  }
}

class UsageBars extends StatelessWidget {
  const UsageBars({
    super.key,
    required this.range,
    required this.bars,
    required this.onlyProxy,
    required this.selected,
    required this.height,
    required this.peak,
    required this.onSelect,
    this.wide = false,
  });

  final UsageRange range;
  final List<UsageSlice> bars;
  final bool onlyProxy;
  final int? selected;
  final double height;
  final num peak;
  final ValueChanged<int?> onSelect;
  final bool wide;

  static double spacingOf(UsageRange range, {required bool wide}) =>
      switch ((range.period, wide)) {
        (UsagePeriod.week, false) => 14,
        (UsagePeriod.week, true) => 28,
        (_, false) => 3,
        (_, true) => 6,
      };

  @override
  Widget build(BuildContext context) {
    final primary = context.colorScheme.primary;
    final direct = DashboardColors.of(context).series2;
    final spacing = spacingOf(range, wide: wide);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragUpdate: (event) {
        final slot = (context.size!.width + spacing) / bars.length;
        final index = ((event.localPosition.dx + spacing / 2) / slot)
            .floor()
            .clamp(0, bars.length - 1);
        if (index != selected && bars[index].shown(onlyProxy).speed > 0) {
          onSelect(index);
        }
      },
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: spacing,
          children: [
            for (final (index, bar) in bars.indexed)
              Expanded(
                child: () {
                  final total = bar.shown(onlyProxy).speed;
                  final alpha = selected == null || selected == index
                      ? 1.0
                      : 0.35;
                  return Semantics(
                    button: total > 0,
                    selected: index == selected,
                    label:
                        '${usageBarName(context, range, index)}, ${dashboardTraffic(total)}',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: total == 0
                          ? null
                          : () => onSelect(index == selected ? null : index),
                      child: UsageBar(
                        total: total,
                        proxied: bar.proxied,
                        peak: peak,
                        height: height,
                        maxWidth: wide ? 44 : 28,
                        proxy: primary.withValues(alpha: alpha),
                        direct: direct.withValues(alpha: alpha),
                      ),
                    ),
                  );
                }(),
              ),
          ],
        ),
      ),
    );
  }
}

class UsageBar extends StatelessWidget {
  const UsageBar({
    super.key,
    required this.total,
    required this.proxied,
    required this.peak,
    required this.height,
    required this.maxWidth,
    required this.proxy,
    required this.direct,
    this.emptyHeight = 0,
  });

  final num total;
  final num proxied;
  final num peak;
  final double height;
  final double maxWidth;
  final Color proxy;
  final Color direct;

  /// How much of an hour or day with no traffic is still drawn.
  final double emptyHeight;

  @override
  Widget build(BuildContext context) {
    final extent = total == 0
        ? emptyHeight
        : math.min(height, math.max(3.0, height * total / peak));
    final lower = proxied == 0
        ? 0.0
        : math.min(extent, math.max(2.0, extent * proxied / total));
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: ClipRSuperellipse(
          clipper: const _BarClipper(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ColoredBox(
                color: direct,
                child: SizedBox(height: extent - lower),
              ),
              ColoredBox(
                color: proxy,
                child: SizedBox(height: lower),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rounds a bar by its width, so a thin one and a wide one keep one shape.
class _BarClipper extends CustomClipper<RSuperellipse> {
  const _BarClipper();

  @override
  RSuperellipse getClip(Size size) => AppRadius.all(
    math.min(AppCorner.sm, (size.width / 4).roundToDouble()),
  ).toRSuperellipse(Offset.zero & size);

  @override
  bool shouldReclip(_BarClipper oldClipper) => false;
}

class UsageSummary extends StatelessWidget {
  const UsageSummary({
    super.key,
    required this.range,
    required this.data,
    required this.onlyProxy,
    required this.selected,
    required this.onSelect,
    required this.onOlder,
    required this.onNewer,
    required this.wide,
  });

  static const _sideWidth = 280.0;
  static const _blockSpacing = 14.0;

  final UsageRange range;
  final TrafficTimeline data;
  final bool onlyProxy;
  final int? selected;
  final ValueChanged<int?> onSelect;
  final VoidCallback? onOlder;
  final VoidCallback? onNewer;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final selected = this.selected;
    final sum = selected == null ? data.sum : data.bars[selected];
    final header = _Header(
      range: range,
      selected: selected,
      onOlder: onOlder,
      onNewer: onNewer,
    );
    final figures = UsageFigures(
      sum: sum,
      onlyProxy: onlyProxy,
      caption: onlyProxy ? context.appLocalizations.onlyStatisticsProxy : null,
    );
    final chart = UsageChart(
      range: range,
      bars: data.bars,
      onlyProxy: onlyProxy,
      emptyLabel: data.sum.shown(onlyProxy).speed > 0
          ? context.appLocalizations.noData
          : context.appLocalizations.usageEmpty,
      selected: selected,
      onSelect: onSelect,
      wide: wide,
    );
    return UsageCard(
      padding: wide
          ? const EdgeInsets.symmetric(horizontal: 22, vertical: 20)
          : const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      child: wide
          ? IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 32,
                children: [
                  SizedBox(
                    width: _sideWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        header,
                        const SizedBox(height: _blockSpacing),
                        figures,
                        const Expanded(child: SizedBox(height: _blockSpacing)),
                        if (!onlyProxy) UsageSplit(sum: sum),
                      ],
                    ),
                  ),
                  Expanded(child: chart),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: _blockSpacing,
              children: [
                header,
                figures,
                chart,
                if (!onlyProxy) UsageSplit(sum: sum),
              ],
            ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.range,
    required this.selected,
    required this.onOlder,
    required this.onNewer,
  });

  final UsageRange range;
  final int? selected;
  final VoidCallback? onOlder;
  final VoidCallback? onNewer;

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final selected = this.selected;
    final title = usageRangeTitle(context, range);
    final subtitle = selected != null
        ? title
        : _usageRangeName(context, range) == null
        ? _usageRangeAge(context, range)
        : usageRangeDates(context, range);
    return Row(
      spacing: 8,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                selected == null
                    ? title
                    : usageBarName(context, range, selected),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.headline.of(context),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _secondary(context),
              ),
            ],
          ),
        ),
        TonalButtonTheme(
          size: TonalButtonSize.section,
          child: TonalButtonGroup(
            size: TonalButtonSize.section,
            children: [
              AppBarActionButton(
                data: IconButtonData(
                  glyph: AppGlyphs.chevronBack,
                  tooltip: l.usagePrevious,
                  onPressed: onOlder,
                ),
              ),
              AppBarActionButton(
                data: IconButtonData(
                  glyph: AppGlyphs.chevronForward,
                  tooltip: l.usageNext,
                  onPressed: onNewer,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class UsageChart extends StatelessWidget {
  const UsageChart({
    super.key,
    required this.onlyProxy,
    required this.emptyLabel,
    required this.range,
    required this.bars,
    required this.selected,
    required this.onSelect,
    required this.wide,
  });

  final UsageRange range;
  final List<UsageSlice> bars;
  final bool onlyProxy;
  final String emptyLabel;
  final int? selected;
  final ValueChanged<int?> onSelect;
  final bool wide;

  static const _peakClearance = 8.0;

  static const _wideBarsHeight = 202.0;

  @override
  Widget build(BuildContext context) {
    final peak = bars.fold<num>(
      0,
      (value, bar) => math.max(value, bar.shown(onlyProxy).speed),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 2 * _peakClearance.ap(context),
          child: Row(
            spacing: 8,
            children: [
              Text(
                dashboardTraffic(peak),
                style: AppTextStyle.caption2
                    .of(context)
                    .copyWith(color: context.colorScheme.onSurfaceVariant),
              ),
              const Expanded(child: Divider(height: 1)),
            ],
          ),
        ),
        Stack(
          alignment: Alignment.center,
          children: [
            UsageBars(
              peak: peak,
              onlyProxy: onlyProxy,
              range: range,
              bars: bars,
              selected: selected,
              onSelect: onSelect,
              height: wide ? _wideBarsHeight : 132,
              wide: wide,
            ),
            if (peak == 0) Text(emptyLabel, style: _secondary(context)),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          spacing: UsageBars.spacingOf(range, wide: wide),
          children: [
            for (var index = 0; index < bars.length; index++)
              Expanded(
                child: _AxisLabel(range: range, index: index, wide: wide),
              ),
          ],
        ),
      ],
    );
  }
}

class _AxisLabel extends StatelessWidget {
  const _AxisLabel({
    required this.range,
    required this.index,
    required this.wide,
  });

  final UsageRange range;
  final int index;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final text = switch (range.period) {
      UsagePeriod.day => index % (wide ? 3 : 6) == 0 ? '$index' : '',
      UsagePeriod.week || UsagePeriod.recent =>
        range.dateOfBar(index) == DateTime(now.year, now.month, now.day)
            ? context.appLocalizations.usageToday
            : DateFormat.E(
                Localizations.localeOf(context).toString(),
              ).format(range.dateOfBar(index)),
      UsagePeriod.month => index % (wide ? 5 : 7) == 0 ? '${index + 1}' : '',
    };
    // Wider than its bar on purpose: only every few bars carry one.
    return SizedBox(
      height: MediaQuery.textScalerOf(context).scale(14),
      child: OverflowBox(
        minWidth: 0,
        maxWidth: 40,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text,
            maxLines: 1,
            softWrap: false,
            style: AppTextStyle.caption2
                .of(context)
                .copyWith(color: context.colorScheme.onSurfaceVariant),
          ),
        ),
      ),
    );
  }
}

class UsageRing extends StatelessWidget {
  const UsageRing({super.key, required this.sum, required this.size});

  final UsageSlice sum;
  final double size;

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final colors = DashboardColors.of(context);
    final empty = sum.all.speed == 0;
    final percent = empty ? 0 : (100 * sum.proxied / sum.all.speed).round();
    return Semantics(
      label: l.usageShare,
      value: empty ? l.usageEmpty : '$percent%',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: PercentRingPainter(
            value: percent / 100,
            strokeScale: 1.12,
            on: context.colorScheme.primary,
            off: empty ? colors.track : colors.series2,
          ),
          child: Padding(
            padding: EdgeInsets.all(size * 0.22),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    empty ? '—' : '$percent%',
                    style: AppTextStyle.headline
                        .of(context, emphasized: true)
                        .toTabular,
                  ),
                  if (!empty)
                    Text(
                      l.usageProxy,
                      style: AppTextStyle.caption2
                          .of(context)
                          .copyWith(
                            color: context.colorScheme.onSurfaceVariant,
                          ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
