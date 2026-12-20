import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/usage.dart';
import 'package:fl_clash/features/form/form.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../dashboard/style.dart';
import '../dashboard/widgets/card.dart';
import 'usage_chart.dart';

part 'usage_rankings.dart';

class UsageDetails extends StatefulWidget {
  const UsageDetails({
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
  State<UsageDetails> createState() => _UsageDetailsState();
}

class _UsageDetailsState extends State<UsageDetails> {
  int? _selected;
  @override
  void didUpdateWidget(UsageDetails oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.data?.first != oldWidget.data?.first ||
        widget.period != oldWidget.period) {
      _selected = null;
    }
  }

  static const _columnsFrom = 840.0;
  static const _periodsWidth = 300.0;
  late final ScrollController _controller;

  @override
  void initState() {
    super.initState();
    _controller = sheetScrollController(context);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _settings() async {
    final data = widget.data;
    if (data == null) return;
    final changed = await showFormSheet<bool>(
      context: context,
      builder: (_) => _RankSettings(data.keep),
    );
    if (changed == true && mounted) widget.onRetry();
  }

  List<Widget> _items(BuildContext context, bool wide) {
    final l = context.appLocalizations;
    final period = widget.period;
    final data = widget.data;
    final periods = SegmentedControl<UsagePeriod>(
      segments: [
        (UsagePeriod.day, l.usageDay),
        (UsagePeriod.week, l.usageWeek),
        (UsagePeriod.month, l.usageMonth),
      ],
      value: period,
      onChanged: (next) => widget.onRange(next, 0),
    );
    return [
      if (wide)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SizedBox(width: _periodsWidth, child: periods),
        )
      else
        periods,
      if (widget.failed || data?.rankError == true)
        TextButton(
          onPressed: widget.onRetry,
          child: Text('${l.usageFailed} · ${l.retry}'),
        ),
      const SizedBox(height: 12),
      if (data != null) ...[
        UsageSummary(
          range: UsageRange(period, data.first, offset: widget.offset),
          data: data,
          onlyProxy: widget.onlyProxy,
          selected: _selected,
          onSelect: (index) => setState(() => _selected = index),
          onOlder: data.earlier
              ? () => widget.onRange(period, widget.offset + 1)
              : null,
          onNewer: widget.offset == 0
              ? null
              : () => widget.onRange(period, widget.offset - 1),
          wide: wide,
        ),
        if (period == UsagePeriod.month &&
            data.bars.fold<num>(
                  0,
                  (sum, bar) => sum + bar.shown(widget.onlyProxy).speed,
                ) <
                data.sum.shown(widget.onlyProxy).speed)
          ListFooter(text: l.usagePartial, last: true),
      ],
      ?widget.status,
      if (data != null) ...[
        ..._rankings(context, data, wide),
        if (data.keep == 0)
          TextButton(onPressed: _settings, child: Text(l.usageRankOff)),
        _Overview(data, wide: wide),
      ],
    ];
  }

  List<Widget> _rankings(
    BuildContext context,
    TrafficTimeline data,
    bool wide,
  ) {
    final l = context.appLocalizations;
    final selected = _selected;
    final historical = data.keep > 0;
    if (data.ranks.length != 3 || (selected != null && !historical)) return [];
    final range = UsageRange(widget.period, data.first, offset: widget.offset);
    final hour = widget.period == UsagePeriod.day && selected != null;
    final day = selected != null && !hour ? range.dateOfBar(selected) : null;
    final note = hour ? l.usageAllDay(usageRangeTitle(context, range)) : null;
    final sections = [
      for (final (group, rows) in data.ranks.indexed)
        if (rows.isNotEmpty)
          _Ranking(
            key: ValueKey(group),
            data: data,
            range: (
              first: day ?? data.first,
              days: day != null || widget.period == UsagePeriod.day
                  ? 1
                  : data.bars.length,
              group: group,
              onlyProxy: widget.onlyProxy,
            ),
            selectedDay: day != null,
            note: note,
          ),
    ];
    return [
      if (sections.isNotEmpty) ...[
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [
              for (final section in sections) Expanded(child: section),
            ],
          )
        else
          ...sections,
        ListFooter(
          text: !historical
              ? l.usageLive
              : data.limited
              ? l.usageLimited
              : l.usageSince,
          last: true,
        ),
      ] else if (data.limited)
        ListFooter(text: l.usageLimited, last: true),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    return Scaffold(
      title: l.trafficUsage,
      iconActions: [
        IconButtonData(
          glyph: AppGlyphs.sliders,
          tooltip: l.usageRetention,
          onPressed: widget.data == null ? null : _settings,
        ),
      ],
      isLoading: widget.data == null && !widget.failed,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final items = _items(context, constraints.maxWidth >= _columnsFrom);
          final padding = context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 20 + context.bottomInset,
          );
          return ArrivalCacheExtentBuilder(
            builder: (cacheExtent) => PrismListView(
              controller: _controller,
              scrollCacheExtent: cacheExtent,
              itemCount: items.length,
              itemBuilder: (_, index) => items[index],
              padding: padding,
            ),
          );
        },
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview(this.data, {required this.wide});

  final TrafficTimeline data;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final rows = [
      Consumer(
        builder: (_, ref, _) =>
            _OverviewRow(l.warpSessionUsage, ref.watch(totalTrafficProvider)),
      ),
      _OverviewRow(l.trafficThisMonth, data.month),
      _OverviewRow(l.trafficAllTime, data.total),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListHeader(title: l.overview),
        if (wide)
          Row(
            spacing: 16,
            children: [
              for (final row in rows) Expanded(child: generateGroup([row])),
            ],
          )
        else
          generateGroup(rows),
      ],
    );
  }
}

class _OverviewRow extends StatelessWidget {
  const _OverviewRow(this.label, this.value);
  final String label;
  final Traffic value;

  @override
  Widget build(BuildContext context) => DecorationListItem(
    title: Text(label),
    subtitle: UsageDirections(value),
    trailing: Text(
      dashboardTraffic(value.speed),
      style: context.listValueStyle.toTabular,
    ),
  );
}
