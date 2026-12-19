import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/usage.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../style.dart';

class UsageRing extends StatelessWidget {
  const UsageRing({super.key, required this.sample});
  final UsageSlice? sample;

  @override
  Widget build(BuildContext context) {
    final labels = context.appLocalizations;
    final value = sample;
    final ratio = value == null || value.all.speed <= 0
        ? null
        : value.proxied / value.all.speed;
    final text = ratio == null
        ? '—'
        : NumberFormat.percentPattern(
            Localizations.localeOf(context).toString(),
          ).format(ratio);
    final colors = DashboardColors.of(context);
    return Semantics(
      label: labels.usageShare,
      value: text,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: 82,
        child: CustomPaint(
          painter: _Ticks(
            ratio,
            context.colorScheme.primary,
            ratio == null ? colors.track : colors.series2,
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    text,
                    style: DashboardText.figure(context, AppTextStyle.headline),
                  ),
                  Text(labels.usageProxy, style: DashboardText.label(context)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Ticks extends CustomPainter {
  const _Ticks(this.ratio, this.active, this.inactive);
  final double? ratio;
  final Color active;
  final Color inactive;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.3;
    const ticks = 60;
    final count = ((ratio ?? 0) * ticks).round();
    for (var i = 0; i < ticks; i++) {
      final angle = 2 * math.pi * i / ticks - math.pi / 2;
      canvas.drawLine(
        center + Offset.fromDirection(angle, r - 9),
        center + Offset.fromDirection(angle, r - 1.5),
        paint..color = i < count ? active : inactive,
      );
    }
  }

  @override
  bool shouldRepaint(_Ticks old) =>
      old.ratio != ratio || old.active != active || old.inactive != inactive;
}

class UsageBars extends StatelessWidget {
  const UsageBars({
    super.key,
    required this.data,
    required this.period,
    required this.onlyProxy,
    this.selected,
    this.onSelect,
  }) : _first = null,
       _bars = null;
  const UsageBars.breakdown({
    super.key,
    required DateTime first,
    required List<UsageSlice> bars,
    required this.period,
    required this.onlyProxy,
    this.onSelect,
    this.selected,
  }) : _first = first,
       _bars = bars,
       data = null;

  final DateTime? _first;
  final List<UsageSlice>? _bars;
  final TrafficTimeline? data;
  final UsagePeriod period;
  final bool onlyProxy;
  final int? selected;
  final ValueChanged<int?>? onSelect;

  @override
  Widget build(BuildContext context) {
    final samples = _bars ?? data?.bars;
    final first = _first ?? data?.first;
    final daily = period == UsagePeriod.day;
    final count = samples?.length ?? 7;
    final colors = DashboardColors.of(context);
    final peak =
        samples?.fold<num>(
          0,
          (v, b) => math.max(v, b.shown(onlyProxy).speed),
        ) ??
        0;
    final locale = Localizations.localeOf(context).toString();
    final week = DateFormat.E(locale);
    final day = DateFormat.MMMd(locale);
    final today = context.appLocalizations.ustbToday;
    return LayoutBuilder(
      builder: (context, room) {
        final slot = room.maxWidth / count;
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final axis = math.min(room.maxHeight, 21 * scale);
        final height = room.maxHeight - axis;
        final bars = <Widget>[];
        for (var i = 0; i < count; i++) {
          final part = samples?[i];
          final amount = part?.shown(onlyProxy).speed ?? 0;

          final date = first == null
              ? null
              : DateTime(first.year, first.month, first.day + i);
          final active = selected == null || selected == i;
          final alpha = active ? 1.0 : 0.30;
          final barHeight = amount <= 0 || peak == 0
              ? math.min(height, 3.0)
              : math.min(height, math.max(4.0, height * amount / peak));
          final fraction = onlyProxy
              ? 1.0
              : amount <= 0
              ? 0.0
              : part!.proxied / amount;
          final label = switch (period) {
            UsagePeriod.day =>
              i % (slot >= 18 * scale ? 3 : 6) == 0 ? '$i' : '',
            UsagePeriod.week => date == null ? '' : week.format(date),
            UsagePeriod.recent =>
              date == null
                  ? ''
                  : i == 6 && slot >= 34 * scale
                  ? today
                  : '${date.day}',
            UsagePeriod.month =>
              i % (slot >= 12 * scale ? 5 : 7) == 0 && i < count - 1
                  ? '${i + 1}'
                  : '',
          };
          final name = date == null
              ? ''
              : daily
              ? '$i:00 – ${i + 1}:00'
              : day.format(date);
          final canSelect = onSelect != null && amount > 0;
          final bar = Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              ClipRSuperellipse(
                borderRadius: AppRadius.all(math.min(5, slot / 6)),
                child: SizedBox(
                  width: math.min(36, slot * (count == 7 ? 0.62 : 0.72)),
                  height: barHeight,
                  child: ColoredBox(
                    color: amount == 0
                        ? colors.track
                        : colors.series2.withValues(alpha: alpha),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: ColoredBox(
                        color: context.colorScheme.primary.withValues(
                          alpha: alpha,
                        ),
                        child: SizedBox(
                          width: double.infinity,
                          height: amount == 0 ? 0 : barHeight * fraction,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: axis,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: OverflowBox(
                    minWidth: 0,
                    maxWidth: count == 7 ? slot : slot * 2.0,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: DashboardText.label(
                          context,
                          color: selected == i
                              ? context.colorScheme.primary
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
          bars.add(
            Expanded(
              child: Semantics(
                label: name,
                value: part == null
                    ? context.appLocalizations.noData
                    : dashboardTraffic(amount),
                excludeSemantics: true,
                selected: selected == i,
                button: canSelect,
                onTap: canSelect
                    ? () => onSelect!(selected == i ? null : i)
                    : null,
                child: bar,
              ),
            ),
          );
        }
        final row = Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: bars,
        );
        if (onSelect == null) return row;
        void select(Offset where, bool toggle) {
          if (slot <= 0) return;
          final i = (where.dx / slot).floor().clamp(0, count - 1);
          if ((samples?[i].shown(onlyProxy).speed ?? 0) <= 0) return;
          if (toggle || selected != i) onSelect!(selected == i ? null : i);
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapUp: (e) => select(e.localPosition, true),
          onHorizontalDragUpdate: (e) => select(e.localPosition, false),
          child: row,
        );
      },
    );
  }
}
