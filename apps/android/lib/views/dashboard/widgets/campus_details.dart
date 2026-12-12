import 'dart:math' as math;

import 'package:fl_clash/common/campus_history.dart';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/interface.dart';
import 'package:fl_clash/providers/campus_usage.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../style.dart';
import 'campus_limits.dart';
import 'card.dart';

class CampusDetails extends ConsumerWidget {
  const CampusDetails({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final labels = context.appLocalizations;
    final state = ref.watch(campusUsageProvider);
    final usage = state.isLoading ? null : state.asData?.value;
    final samples = ref.watch(campusHistoryProvider);
    final history = samples.asData?.value;
    final limits = ref.watch(campusLimitsProvider);
    final settings = limits.asData?.value;
    final quota = settings?.quotaMB;
    return Scaffold(
      titleWidget: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Text(labels.ustbUsage),
      ),
      iconActions: [
        IconButtonData(
          glyph: AppGlyphs.sliders,
          tooltip: limits.hasError ? labels.retry : labels.ustbAlerts,
          isLoading: limits.isLoading,
          onPressed: () {
            if (settings == null) {
              ref.invalidate(campusLimitsProvider);
              return;
            }
            showFormSheet<void>(
              context: context,
              builder: (_) => CampusLimitsForm(settings),
            );
          },
        ),
        IconButtonData(
          glyph: AppGlyphs.refresh,
          tooltip: labels.ustbRefresh,
          isLoading: state.isLoading,
          onPressed: state.isLoading
              ? null
              : () => ref.invalidate(campusUsageProvider),
        ),
      ],
      body: Builder(
        builder: (context) => ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            context.contentTopPadding,
            16,
            context.bottomInset + 16,
          ),
          children: [
            if (usage == null)
              Text(
                state.isLoading
                    ? labels.loading
                    : state.hasError
                    ? labels.ustbUnavailable
                    : labels.ustbSignIn,
              )
            else ...[
              if (quota != null && quota > 0 || usage.balanceFen != null) ...[
                _Summary(usage, settings),
                const SizedBox(height: 12),
              ],
              _Trend(
                history != null && history.days.isNotEmpty
                    ? history
                    : CampusHistory([CampusDay.sample(usage, null)]),
                updatedAt: usage.updatedAt,
                warning: quota == null && settings?.warnUsage(usage) == true,
              ),
              if (samples.hasError) Text(labels.cannotSave),
            ],
          ],
        ),
      ),
    );
  }
}

class _Amounts {
  _Amounts(String locale)
    : _number = NumberFormat('#,##0.##', locale),
      _precise = NumberFormat('#,##0.00', locale);

  final NumberFormat _number, _precise;

  String exact(num mb) => '${_precise.format(mb)} MB';
  String balance(int fen) => '¥${_precise.format(fen / 100)}';

  (String, String) size(num mb) => mb >= 1000
      ? (_number.format(mb / 1000), 'GB')
      : (_number.format(mb), 'MB');

  String increase(num? mb) {
    if (mb == null) return '—';
    final (number, unit) = size(mb);
    return '+$number $unit';
  }
}

class _Summary extends StatelessWidget {
  const _Summary(this.usage, this.limits);
  final CampusUsage usage;
  final CampusLimits? limits;

  @override
  Widget build(BuildContext context) {
    final labels = context.appLocalizations;
    final amounts = _Amounts(labels.localeName);
    final quota = limits?.quotaMB;
    final balance = usage.balanceFen;
    final warning = limits?.warnUsage(usage) == true;
    final low = limits?.warnBalance(usage) == true;
    final colors = context.colorScheme;
    final ratio = quota != null && quota > 0 ? usage.ipv4MB / quota : null;
    if (ratio == null && balance != null) {
      return DashboardBlock(
        radius: AppCorner.xl,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        color: DashboardColors.of(context).card,
        child: Tooltip(
          message: low ? labels.ustbLow : '',
          child: Row(
            spacing: 6,
            children: [
              Expanded(
                child: Text(
                  labels.ustbBalance,
                  style: DashboardText.unit(context),
                ),
              ),
              Flexible(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  spacing: 6,
                  children: [
                    if (low)
                      GlyphIcon(
                        AppGlyphs.warning,
                        size: 16,
                        color: colors.warning,
                      ),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          amounts.balance(balance),
                          style: DashboardText.figure(
                            context,
                            AppTextStyle.title3,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    final percent = NumberFormat.percentPattern(labels.localeName);
    final share = switch (ratio) {
      null => '',
      > 0 && < .01 => '<${percent.format(.01)}',
      > .99 && < 1 => '>${percent.format(.99)}',
      _ => percent.format(ratio),
    };
    final message = [
      if (warning)
        limits!.overQuota(usage) ? labels.ustbExceeded : labels.ustbWarning,
      if (ratio != null)
        'IPv4  ${amounts.exact(usage.ipv4MB)} / ${amounts.exact(quota!)}',
    ].join('\n');
    return DashboardBlock(
      radius: AppCorner.xl,
      padding: const EdgeInsets.all(16),
      color: DashboardColors.of(context).card,
      child: Row(
        spacing: 12,
        children: [
          if (ratio != null) ...[
            Tooltip(
              message: message,
              child: CustomPaint(
                painter: _QuotaPainter(
                  ratio,
                  warning ? colors.warning : colors.primary,
                  DashboardColors.of(context).track,
                ),
                child: SizedBox.square(
                  dimension: 88,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            share,
                            style: DashboardText.figure(
                              context,
                              AppTextStyle.title2,
                            ),
                          ),
                          Text(
                            labels.usedShort,
                            style: DashboardText.unit(
                              context,
                              AppTextStyle.footnote,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _Reading(
                labels.ustbRemaining,
                amounts.size(math.max(0, quota! - usage.ipv4MB)),
                tooltip: message,
                warning: warning,
              ),
            ),
          ],
          if (balance != null)
            Expanded(
              child: _Reading(
                labels.ustbBalance,
                (amounts.balance(balance), ''),
                tooltip: low ? labels.ustbLow : '',
                warning: low,
              ),
            ),
        ],
      ),
    );
  }
}

class _QuotaPainter extends CustomPainter {
  const _QuotaPainter(this.ratio, this.color, this.track);

  final double ratio;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 8.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawOval(rect, paint);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * ratio.clamp(0, 1),
      false,
      paint..color = color,
    );
  }

  @override
  bool shouldRepaint(_QuotaPainter old) =>
      old.ratio != ratio || old.color != color || old.track != track;
}

class _Reading extends StatelessWidget {
  const _Reading(
    this.label,
    this.value, {
    required this.tooltip,
    this.series,
    this.warning = false,
  });

  final String label, tooltip;
  final (String, String) value;
  final Color? series;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final (number, unit) = value;
    return Tooltip(
      message: tooltip,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                if (series != null) _Dot(series!),
                Text(label, style: DashboardText.unit(context)),
                if (warning)
                  GlyphIcon(AppGlyphs.warning, size: 16, color: colors.warning),
              ],
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text.rich(
              TextSpan(
                text: number,
                style: DashboardText.figure(context, AppTextStyle.title1),
                children: [
                  if (unit.isNotEmpty)
                    TextSpan(
                      text: ' $unit',
                      style: DashboardText.unit(context, AppTextStyle.callout),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    child: const SizedBox.square(dimension: 8),
  );
}

class _Trend extends StatefulWidget {
  const _Trend(this.history, {required this.updatedAt, required this.warning});
  final CampusHistory history;
  final DateTime updatedAt;
  final bool warning;

  @override
  State<_Trend> createState() => _TrendState();
}

class _TrendState extends State<_Trend> {
  int _length = 7;
  int? _selection;

  @override
  Widget build(BuildContext context) {
    final labels = context.appLocalizations;
    final days = widget.history.window(_length);
    final amounts = _Amounts(labels.localeName);
    final end = widget.history.days.last.date;
    final selected = _selection ?? _length - 1;
    final sample = days[selected];
    final latest = selected == _length - 1;
    final daily = sample?.today.v4 != null || sample?.today.v6 != null;
    final monthly = sample?.month.v4 != null || sample?.month.v6 != null;
    final colors = DashboardColors.of(context);
    final v4 = context.colorScheme.primary;
    final v6 = colors.series2;
    final plotHeight = MediaQuery.sizeOf(context).height < 760 ? 112.0 : 144.0;
    final highest = days.nonNulls.fold<num>(
      1,
      (a, b) => math.max(a, b.v4 + b.v6),
    );

    String date(int index) => end
        .subtract(Duration(days: _length - index - 1))
        .toIso8601String()
        .substring(5, 10);
    String caption(int index) {
      final day = days[index];
      if (day == null) return '${date(index)} · ${labels.noData}';
      return '${date(index)}   IPv4  ${amounts.exact(day.v4)}   IPv6  ${amounts.exact(day.v6)}';
    }

    void select(int index) {
      if (index == (_selection ?? _length - 1)) return;
      setState(() => _selection = index);
    }

    Widget bar(int index) {
      final day = days[index];
      final active = index == selected;
      return Expanded(
        child: Semantics(
          label: caption(index),
          selected: active,
          button: true,
          child: PressSurface(
            shape: AppShape.all(6),
            fill: const Color(0x00000000),
            onPressed: () => select(index),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: 10,
              children: [
                if (day == null)
                  SizedBox(
                    width: _length == 7 ? 12 : 4,
                    height: 2,
                    child: ColoredBox(color: active ? v4 : colors.track),
                  )
                else
                  FractionallySizedBox(
                    widthFactor: _length == 7 ? .48 : .68,
                    child: ClipRSuperellipse(
                      borderRadius: BorderRadius.circular(5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (value, color) in [
                            (day.v6, v6),
                            (day.v4, v4),
                          ])
                            SizedBox(
                              height: plotHeight * value / highest,
                              child: ColoredBox(
                                color: active
                                    ? color
                                    : color.withValues(alpha: .66),
                              ),
                            ),
                          if (day.v4 + day.v6 == 0)
                            SizedBox(height: 2, child: ColoredBox(color: v4)),
                        ],
                      ),
                    ),
                  ),
                if (_length == 7)
                  ExcludeSemantics(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        date(index).substring(3),
                        style:
                            DashboardText.unit(
                              context,
                              AppTextStyle.footnote,
                            ).copyWith(
                              color: active
                                  ? v4
                                  : context.colorScheme.onSurfaceVariant,
                            ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    Widget changes(String period, CampusChange change) {
      Widget amount(String protocol, num? value, Color color) => Expanded(
        flex: 3,
        child: Tooltip(
          message:
              '$protocol  ${value == null ? labels.noData : amounts.exact(value)}',
          child: Row(
            spacing: 6,
            children: [
              _Dot(color),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    amounts.increase(value),
                    style: DashboardText.figure(context, AppTextStyle.callout),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      return Row(
        spacing: 8,
        children: [
          Expanded(
            flex: 2,
            child: FittedBox(
              alignment: AlignmentDirectional.centerStart,
              fit: BoxFit.scaleDown,
              child: Text(period, style: DashboardText.unit(context)),
            ),
          ),
          amount('IPv4', change.v4, v4),
          amount('IPv6', change.v6, v6),
        ],
      );
    }

    return DashboardBlock(
      radius: AppCorner.xl,
      color: colors.card,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            spacing: 8,
            children: [
              Flexible(
                child: Tooltip(
                  message: latest
                      ? labels.profileUpdatedAt(widget.updatedAt.showFull)
                      : '',
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      date(selected),
                      style: DashboardText.figure(
                        context,
                        AppTextStyle.headline,
                      ),
                    ),
                  ),
                ),
              ),
              Flexible(
                flex: 3,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SegmentedControl<int>(
                    segments: [(7, labels.ustbSeven), (30, labels.ustbThirty)],
                    value: _length,
                    onChanged: (length) => setState(() {
                      _length = length;
                      _selection = null;
                    }),
                    size: TonalButtonSize.compact,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: _Reading(
                  'IPv4',
                  sample == null ? ('—', '') : amounts.size(sample.v4),
                  tooltip: sample == null
                      ? labels.noData
                      : [
                          if (latest && widget.warning) labels.ustbWarning,
                          amounts.exact(sample.v4),
                        ].join('\n'),
                  series: v4,
                  warning: latest && widget.warning,
                ),
              ),
              Expanded(
                child: _Reading(
                  'IPv6',
                  sample == null ? ('—', '') : amounts.size(sample.v6),
                  tooltip: sample == null
                      ? labels.noData
                      : amounts.exact(sample.v6),
                  series: v6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: plotHeight + (_length == 7 ? 46 : 8),
            child: LayoutBuilder(
              builder: (context, constraints) {
                void scrub(double x) {
                  final index = (x / constraints.maxWidth * _length).floor();
                  select(index.clamp(0, _length - 1));
                }

                return GestureDetector(
                  excludeFromSemantics: true,
                  onHorizontalDragStart: (event) =>
                      scrub(event.localPosition.dx),
                  onHorizontalDragUpdate: (event) =>
                      scrub(event.localPosition.dx),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (var i = 0; i < _length; i++) bar(i)],
                  ),
                );
              },
            ),
          ),
          if (_length != 7) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  date(0),
                  style: DashboardText.unit(context, AppTextStyle.footnote),
                ),
                Text(
                  date(_length - 1),
                  style: DashboardText.unit(context, AppTextStyle.footnote),
                ),
              ],
            ),
          ],
          if (sample == null || daily || monthly) const Divider(height: 36),
          if (sample == null)
            Center(
              child: Text(labels.noData, style: DashboardText.unit(context)),
            )
          else ...[
            if (daily)
              changes(latest ? labels.ustbToday : labels.ustbDay, sample.today),
            if (daily && monthly) const SizedBox(height: 14),
            if (monthly)
              changes(
                latest ? labels.trafficThisMonth : labels.ustbMonth,
                sample.month,
              ),
          ],
        ],
      ),
    );
  }
}
