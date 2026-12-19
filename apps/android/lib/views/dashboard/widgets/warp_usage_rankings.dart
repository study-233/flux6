part of 'warp_usage_details.dart';

class _RankSettings extends ConsumerStatefulWidget {
  const _RankSettings(this.keep);
  final int keep;
  @override
  ConsumerState<_RankSettings> createState() => _RankSettingsState();
}

class _RankSettingsState extends ConsumerState<_RankSettings> {
  late int keep = widget.keep;
  bool saving = false;
  String? error;

  Future<void> save({bool clear = false}) async {
    if (saving) return;
    final l = context.appLocalizations;
    setState(() => saving = true);
    try {
      if (clear || keep < widget.keep) {
        final accepted = await dialogs.showMessage(
          title: l.usageErase,
          message: TextSpan(
            text: clear || keep == 0 ? l.usageEraseAll : l.usageEraseConfirm,
          ),
          destructive: true,
          confirmText: l.delete,
        );
        if (!mounted || accepted != true) return;
      }
      final core = ref.read(coreHandlerProvider);
      if (clear) {
        await core.clearRankHistory();
      } else {
        await core.setRankHistory(keep);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on Exception {
      if (mounted) setState(() => error = l.cannotSave);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    return FormPage(
      title: l.usageRetention,
      onSave: save,
      saving: saving,
      error: error,
      children: [
        AbsorbPointer(
          absorbing: saving,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              SizedBox(
                height: context.contentTopPadding - context.sectionsTopPadding,
              ),
              SegmentedControl<int>(
                segments: [
                  (0, l.disabled),
                  (7, l.ustbSeven),
                  (30, l.ustbThirty),
                ],
                value: keep,
                onChanged: (v) => setState(() => keep = v),
                stretches: true,
                size: TonalButtonSize.bar,
              ),
              Text(
                l.usageKeepHint,
                style: AppTextStyle.subheadline.of(context),
              ),
              if (widget.keep > 0)
                TextButton(
                  onPressed: () => save(clear: true),
                  child: Text(
                    l.usageErase,
                    style: TextStyle(color: context.colorScheme.error),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Rankings extends ConsumerStatefulWidget {
  const _Rankings(this.data, this.period, this.selected, this.onlyProxy);
  final TrafficTimeline data;
  final UsagePeriod period;
  final int? selected;
  final bool onlyProxy;
  @override
  ConsumerState<_Rankings> createState() => _RankingsState();
}

class _RankingsState extends ConsumerState<_Rankings> {
  int? _group;
  int get group =>
      _group ?? widget.data.ranks.indexWhere((g) => g.isNotEmpty).clamp(0, 2);
  bool get selectedDay =>
      widget.selected != null && widget.period != UsagePeriod.day;
  UsageRankRange get range {
    final data = widget.data;
    final start = data.first;
    return (
      first: selectedDay
          ? DateTime(start.year, start.month, start.day + widget.selected!)
          : start,
      days: selectedDay || widget.period == UsagePeriod.day
          ? 1
          : data.bars.length,
      group: group,
      onlyProxy: widget.onlyProxy,
    );
  }

  Future<UsageRankPage>? _selectedPage;
  void _readSelection() {
    _selectedPage = selectedDay
        ? ref.read(coreHandlerProvider).trafficRanks(range)
        : null;
  }

  @override
  void initState() {
    super.initState();
    _readSelection();
  }

  @override
  void didUpdateWidget(_Rankings oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected ||
        oldWidget.onlyProxy != widget.onlyProxy ||
        oldWidget.data != widget.data) {
      _readSelection();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final historical = widget.data.keep > 0;
    final current = range;
    final labels = [l.app, l.domain, l.proxyNode];
    final title = labels[group];
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  historical ? l.usageHistory : l.usageLive,
                  style: DashboardText.rowTitle(context),
                ),
              ),
              if (historical)
                TextButton(
                  onPressed: () => showNestedSheet<void>(
                    context,
                    builder: (_) => _RankingPage(current, title),
                  ),
                  child: Text(l.viewAll),
                ),
            ],
          ),
          SegmentedControl<int>(
            size: TonalButtonSize.compact,
            segments: [for (final (i, name) in labels.indexed) (i, name)],
            value: group,
            onChanged: (i) => setState(() {
              _group = i;
              _readSelection();
            }),
            stretches: true,
          ),
          if (_selectedPage != null)
            FutureBuilder<UsageRankPage>(
              key: ValueKey(current),
              future: _selectedPage,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return TextButton(
                    onPressed: () => setState(_readSelection),
                    child: Text(l.retry),
                  );
                }
                if (!snapshot.hasData) return Text(l.loading);
                return _RankList(
                  current,
                  snapshot.requireData.rows.take(5).toList(),
                );
              },
            )
          else
            _RankList(historical ? current : null, widget.data.ranks[group]),
          if (historical)
            Text(
              widget.data.limited
                  ? l.usageLimited
                  : '${l.usageSince} · ${_dates(context, current)}',
              style: DashboardText.label(context),
            ),
        ],
      ),
    );
  }
}

String _dates(BuildContext context, UsageRankRange range) {
  final format = DateFormat.MMMd(Localizations.localeOf(context).toString());
  final f = range.first;
  if (range.days == 1) return format.format(f);
  return '${format.format(f)} – ${format.format(DateTime(f.year, f.month, f.day + range.days - 1))}';
}

class _RankList extends StatelessWidget {
  const _RankList(this.range, this.rows);
  final UsageRankRange? range;
  final List<UsageRank> rows;
  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return Center(
        child: Text(
          context.appLocalizations.noData,
          style: DashboardText.label(context),
        ),
      );
    }
    return Column(
      children: [
        for (final row in rows) _RankRow(range, row, rows.first.traffic.speed),
      ],
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow(this.range, this.row, this.peak);
  final UsageRankRange? range;
  final UsageRank row;
  final num peak;
  @override
  Widget build(BuildContext context) {
    final current = range;
    final body = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          DashboardCappedRow(
            start: Tooltip(
              message: row.name,
              child: Text(
                row.name,
                style: AppTextStyle.subheadline.of(context),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            end: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 5,
              children: [
                Text(
                  dashboardTraffic(row.traffic.speed),
                  style: DashboardText.figure(context, AppTextStyle.footnote),
                ),
                if (current != null)
                  const GlyphIcon(AppGlyphs.chevronForward, size: 12),
              ],
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: peak > 0
                  ? (row.traffic.speed / peak).clamp(0.0, 1.0)
                  : 0,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  shape: AppShape.full,
                  color: context.colorScheme.primary,
                ),
                child: const SizedBox(height: 5),
              ),
            ),
          ),
        ],
      ),
    );
    if (current == null) return body;
    return ListItem(
      title: body,
      onTap: () => showNestedSheet<void>(
        context,
        builder: (_) => _RankingPage(current, row.name, name: row.name),
      ),
    );
  }
}

class _RankingPage extends ConsumerStatefulWidget {
  const _RankingPage(this.range, this.title, {this.name});
  final UsageRankRange range;
  final String title;
  final String? name;
  @override
  ConsumerState<_RankingPage> createState() => _RankingPageState();
}

class _RankingPageState extends ConsumerState<_RankingPage> {
  int page = 0;
  String search = '';
  int? selected;
  Timer? debounce;
  late Future<UsageRankPage> result = _read();
  Future<UsageRankPage> _read() => ref
      .read(coreHandlerProvider)
      .trafficRanks(
        widget.range,
        name: widget.name,
        search: search,
        page: page,
      );
  void _load(int next) => setState(() {
    page = next;
    result = _read();
  });
  void _search(String value) {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 220), () {
      search = value;
      _load(0);
    });
  }

  @override
  void dispose() {
    debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final range = widget.range;
    final l = context.appLocalizations;
    return Scaffold(
      title: widget.title,
      searchState: widget.name == null
          ? AppBarSearchState(onSearch: _search)
          : null,
      body: FutureBuilder<UsageRankPage>(
        future: result,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => _load(page),
                child: Text('${l.usageFailed} · ${l.retry}'),
              ),
            );
          }
          if (snapshot.connectionState != ConnectionState.done) {
            return Center(child: Text(l.loading));
          }
          final data = snapshot.requireData;
          final rows = data.rows;
          final padding = EdgeInsets.fromLTRB(
            16,
            context.contentTopPadding,
            16,
            context.bottomInset + 16,
          );
          if (widget.name != null) {
            final i = selected;
            final sample = i == null ? data.sum : data.bars[i];
            final shown = sample.shown(range.onlyProxy);
            final f = range.first;
            return ListView(
              padding: padding,
              children: [
                _Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 14,
                    children: [
                      Text(
                        widget.name!,
                        style: DashboardText.rowTitle(context),
                      ),
                      Text(
                        i == null
                            ? _dates(context, range)
                            : DateFormat.MMMEd(
                                Localizations.localeOf(context).toString(),
                              ).format(DateTime(f.year, f.month, f.day + i)),
                        style: DashboardText.label(context),
                      ),
                      Row(
                        spacing: 10,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 6,
                              children: [
                                DashboardFitText(
                                  dashboardTraffic(shown.speed),
                                  style: DashboardText.figure(
                                    context,
                                    AppTextStyle.largeTitle,
                                  ),
                                ),
                                _Directions(shown),
                              ],
                            ),
                          ),
                          UsageRing(sample: sample),
                        ],
                      ),
                      if (!range.onlyProxy)
                        Wrap(
                          spacing: 16,
                          runSpacing: 4,
                          children: [
                            Text(
                              '${l.usageProxy}  ${dashboardTraffic(sample.proxied)}',
                            ),
                            Text(
                              '${l.direct}  ${dashboardTraffic(sample.direct)}',
                            ),
                          ],
                        ),
                      if (data.bars.length > 1)
                        SizedBox(
                          height: 154,
                          child: UsageBars.breakdown(
                            first: f,
                            bars: data.bars,
                            period: range.days == 7
                                ? UsagePeriod.week
                                : UsagePeriod.month,
                            onlyProxy: range.onlyProxy,
                            selected: selected,
                            onSelect: (v) => setState(() => selected = v),
                          ),
                        ),
                      if (data.limited)
                        Text(
                          l.usageLimited,
                          style: DashboardText.label(context),
                        ),
                    ],
                  ),
                ),
              ],
            );
          }
          final pages = page > 0 || data.more;
          return PrismListView(
            key: ValueKey((page, search)),
            padding: padding,
            itemCount: rows.length + (pages ? 2 : 1),
            itemBuilder: (context, i) {
              if (i == 0) {
                return Column(
                  children: [
                    Text(
                      _dates(context, range),
                      style: DashboardText.rowTitle(context),
                    ),
                    if (data.limited) Text(l.usageLimited),
                    if (rows.isEmpty) Text(l.noData),
                  ],
                );
              }
              if (i <= rows.length) {
                return _RankRow(range, rows[i - 1], rows.first.traffic.speed);
              }
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  DashboardIconButton(
                    glyph: AppGlyphs.chevronBack,
                    tooltip: l.usagePrevious,
                    onPressed: page == 0 ? null : () => _load(page - 1),
                  ),
                  Text('${page + 1}'),
                  DashboardIconButton(
                    glyph: AppGlyphs.chevronForward,
                    tooltip: l.usageNext,
                    onPressed: data.more ? () => _load(page + 1) : null,
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
