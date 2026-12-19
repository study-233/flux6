import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/features/form/form.dart';
import 'package:fl_clash/core/usage.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../style.dart';
import 'card.dart';
import 'warp_usage_chart.dart';

part 'warp_usage_rankings.dart';

class WarpUsageDetails extends StatefulWidget {
  const WarpUsageDetails({
    super.key,
    required this.data,
    required this.period,
    required this.offset,
    required this.onlyProxy,
    required this.failed,
    required this.onRetry,
    required this.onRange,
    this.status,
  });
  final TrafficTimeline? data;
  final UsagePeriod period;
  final int offset;
  final bool onlyProxy;
  final bool failed;
  final VoidCallback onRetry;
  final void Function(UsagePeriod, int) onRange;
  final Widget? status;
  @override
  State<WarpUsageDetails> createState() => _WarpUsageDetailsState();
}

class _WarpUsageDetailsState extends State<WarpUsageDetails> {
  int? _selected;
  @override
  void didUpdateWidget(WarpUsageDetails oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.data?.first != oldWidget.data?.first ||
        widget.period != oldWidget.period) {
      _selected = null;
    }
  }

  String _header(BuildContext context) {
    final f = widget.data?.first;
    if (f == null) return '—';
    final locale = Localizations.localeOf(context).toString();
    final date = DateFormat.MMMd(locale);
    if (_selected case final i?) {
      if (widget.period == UsagePeriod.day) {
        return '${date.format(f)}  $i:00 – ${i + 1}:00';
      }
      return DateFormat.MMMEd(
        locale,
      ).format(DateTime(f.year, f.month, f.day + i));
    }
    return switch (widget.period) {
      UsagePeriod.month => DateFormat.yMMM(locale).format(f),
      UsagePeriod.week =>
        '${date.format(f)} – ${date.format(DateTime(f.year, f.month, f.day + 6))}',
      _ => DateFormat.MMMEd(locale).format(f),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final data = widget.data;
    final period = widget.period;
    final selected = _selected;
    final sample = selected == null ? data?.sum : data?.bars[selected];
    final shown = sample?.shown(widget.onlyProxy);
    final partial =
        data != null &&
        period == UsagePeriod.month &&
        data.bars.fold<num>(
              0,
              (sum, v) => sum + v.shown(widget.onlyProxy).speed,
            ) <
            data.sum.shown(widget.onlyProxy).speed;
    final header = Row(
      children: [
        Expanded(
          child: DashboardFitText(
            _header(context),
            style: AppTextStyle.headline.of(context, emphasized: true),
          ),
        ),
        DashboardIconButton(
          glyph: AppGlyphs.chevronBack,
          tooltip: l.usagePrevious,
          onPressed: data?.earlier == true
              ? () => widget.onRange(period, widget.offset + 1)
              : null,
        ),
        DashboardIconButton(
          glyph: AppGlyphs.chevronForward,
          tooltip: l.usageNext,
          onPressed: widget.offset > 0
              ? () => widget.onRange(period, widget.offset - 1)
              : null,
        ),
      ],
    );
    final figures = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        header,
        Row(
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(
                    widget.onlyProxy ? l.onlyStatisticsProxy : l.total,
                    style: DashboardText.label(context),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text.rich(
                      TextSpan(
                        text: shown?.speed.traffic.value ?? '—',
                        style: DashboardText.figure(
                          context,
                          AppTextStyle.largeTitle,
                        ),
                        children: [
                          if (shown != null)
                            TextSpan(
                              text: ' ${shown.speed.traffic.unit}',
                              style: DashboardText.unit(context),
                            ),
                        ],
                      ),
                      maxLines: 1,
                    ),
                  ),
                  _Directions(shown),
                ],
              ),
            ),
            UsageRing(sample: sample),
          ],
        ),
        if (!widget.onlyProxy)
          Row(
            spacing: 10,
            children: [
              for (final (label, value, color) in [
                (l.usageProxy, sample?.proxied, context.colorScheme.primary),
                (l.direct, sample?.direct, DashboardColors.of(context).series2),
              ])
                Expanded(
                  child: DashboardBlock(
                    radius: AppCorner.lg,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 3,
                      children: [
                        Row(
                          spacing: 5,
                          children: [
                            DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: color,
                              ),
                              child: const SizedBox.square(dimension: 8),
                            ),
                            Flexible(
                              child: Text(
                                label,
                                style: DashboardText.label(context),
                              ),
                            ),
                          ],
                        ),
                        DashboardFitText(
                          value == null ? '—' : dashboardTraffic(value),
                          style: DashboardText.figure(
                            context,
                            AppTextStyle.headline,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
    final chart = SizedBox(
      height: 160,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: UsageBars(
              data: data,
              period: period,
              onlyProxy: widget.onlyProxy,
              selected: selected,
              onSelect: (i) => setState(() => _selected = i),
            ),
          ),
          if (data != null &&
              data.bars.every((b) => b.shown(widget.onlyProxy).speed == 0))
            Text(
              partial ? l.noData : l.usageEmpty,
              style: DashboardText.label(context),
            ),
        ],
      ),
    );
    Future<void> settings() async {
      if (data == null) return;
      final changed = await showFormSheet<bool>(
        context: context,
        builder: (_) => _RankSettings(data.keep),
      );
      if (changed == true && mounted) widget.onRetry();
    }

    return Scaffold(
      title: l.trafficUsage,
      iconActions: [
        IconButtonData(
          glyph: AppGlyphs.sliders,
          tooltip: l.usageRetention,
          onPressed: data == null ? null : settings,
        ),
      ],
      isLoading: data == null && !widget.failed,
      body: Builder(
        builder: (context) => ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            context.contentTopPadding,
            16,
            context.bottomInset + 16,
          ),
          children: [
            SegmentedControl<UsagePeriod>(
              segments: [
                (UsagePeriod.day, l.usageDay),
                (UsagePeriod.week, l.usageWeek),
                (UsagePeriod.month, l.usageMonth),
              ],
              value: period,
              onChanged: (next) => widget.onRange(next, 0),
              size: TonalButtonSize.bar,
              stretches: true,
            ),
            if (widget.failed)
              TextButton(
                onPressed: widget.onRetry,
                child: Text('${l.usageFailed} · ${l.retry}'),
              ),
            const SizedBox(height: 12),
            _Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 18,
                children: [
                  figures,
                  chart,
                  if (partial)
                    Text(l.usagePartial, style: DashboardText.label(context)),
                ],
              ),
            ),
            if (widget.status case final status?) ...[
              const SizedBox(height: 12),
              status,
            ],
            const SizedBox(height: 12),
            _Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: [
                  Text(l.overview, style: DashboardText.rowTitle(context)),
                  Consumer(
                    builder: (_, ref, _) => _OverviewRow(
                      l.warpSessionUsage,
                      ref.watch(totalTrafficProvider),
                    ),
                  ),
                  _OverviewRow(l.trafficThisMonth, data?.month),
                  _OverviewRow(l.trafficAllTime, data?.total),
                ],
              ),
            ),
            if (data != null) ...[
              if (data.rankError)
                TextButton(
                  onPressed: widget.onRetry,
                  child: Text('${l.usageFailed} · ${l.retry}'),
                ),
              if (data.ranks.length == 3 &&
                  (selected == null || data.keep > 0)) ...[
                const SizedBox(height: 12),
                _Rankings(data, period, selected, widget.onlyProxy),
              ],
              if (data.keep == 0)
                TextButton(onPressed: settings, child: Text(l.usageRankOff)),
            ],
          ],
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => DashboardBlock(
    color: DashboardColors.of(context).card,
    radius: AppCorner.xl,
    padding: const EdgeInsets.all(16),
    child: child,
  );
}

class _Directions extends StatelessWidget {
  const _Directions(this.value);
  final Traffic? value;
  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final style = DashboardText.label(context);
    return Wrap(
      spacing: 10,
      runSpacing: 3,
      children: [
        for (final (icon, label, n) in [
          (AppGlyphs.arrowDown, l.download, value?.down),
          (AppGlyphs.arrowUp, l.upload, value?.up),
        ])
          Semantics(
            label: label,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 3,
              children: [
                GlyphIcon(icon, size: 13, color: style.color),
                Flexible(
                  child: Text(
                    n == null ? '—' : dashboardTraffic(n),
                    style: style,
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

class _OverviewRow extends StatelessWidget {
  const _OverviewRow(this.label, this.value);
  final String label;
  final Traffic? value;
  @override
  Widget build(BuildContext context) => DashboardCappedRow(
    start: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 3,
      children: [
        Text(label, style: AppTextStyle.subheadline.of(context)),
        _Directions(value),
      ],
    ),
    end: Text(
      value == null ? '—' : dashboardTraffic(value!.speed),
      style: DashboardText.figure(context, AppTextStyle.headline),
    ),
  );
}
