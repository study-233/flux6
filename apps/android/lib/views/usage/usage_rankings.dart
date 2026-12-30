part of 'usage_details.dart';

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

class _Ranking extends ConsumerStatefulWidget {
  const _Ranking({
    super.key,
    required this.data,
    required this.range,
    required this.selectedDay,
    required this.note,
  });

  final TrafficTimeline data;
  final UsageRankRange range;
  final bool selectedDay;
  final String? note;

  @override
  ConsumerState<_Ranking> createState() => _RankingState();
}

class _RankingState extends ConsumerState<_Ranking> {
  Future<UsageRankPage>? _selectedPage;

  void _readSelection() {
    _selectedPage = widget.selectedDay
        ? ref.read(coreHandlerProvider).trafficRanks(widget.range)
        : null;
  }

  @override
  void initState() {
    super.initState();
    _readSelection();
  }

  @override
  void didUpdateWidget(_Ranking oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.range != widget.range || oldWidget.data != widget.data) {
      _readSelection();
    }
  }

  @override
  Widget build(BuildContext context) {
    final range = widget.range;
    if (_selectedPage == null) {
      return _section(context, widget.data.ranks[range.group]);
    }
    return FutureBuilder<UsageRankPage>(
      key: ValueKey(range),
      future: _selectedPage,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return TextButton(
            onPressed: () => setState(_readSelection),
            child: Text(context.appLocalizations.retry),
          );
        }
        if (!snapshot.hasData) return Text(context.appLocalizations.loading);
        return _section(context, snapshot.requireData.rows.take(5).toList());
      },
    );
  }

  Widget _section(BuildContext context, List<UsageRank> rows) {
    final l = context.appLocalizations;
    final range = widget.range;
    if (rows.isEmpty && range.group != _appGroup) {
      return const SizedBox.shrink();
    }
    final historical = widget.data.keep > 0;
    final title = [l.usageApps, l.usageDomains, l.usageNodes][range.group];
    final all = [
      l.usageAllApps,
      l.usageAllDomains,
      l.usageAllNodes,
    ][range.group];
    final note = widget.note;
    final largest = rows.firstOrNull?.traffic.speed ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListHeader(
          title: title,
          trailing: note == null
              ? null
              : Text(note, style: context.listCaptionStyle),
        ),
        generateGroup([
          if (rows.isEmpty)
            DecorationListItem(
              title: Text(
                historical ? l.noData : l.usageNoApps,
                style: context.listCaptionStyle,
              ),
            ),
          for (final row in rows)
            MemoBuilder(
              inputs: [range, historical, row, largest],
              builder: (_) =>
                  _RankRow(range, row, largest, historical: historical),
            ),
          if (historical && rows.isNotEmpty)
            DecorationListItem(
              title: Text(all),
              trailing: GlyphIcon(
                AppGlyphs.chevronForward,
                size: 16,
                color: context.colorScheme.onSurfaceVariant,
              ),
              onPressed: () =>
                  BaseNavigator.push(context, _RankingPage(range, title)),
            ),
        ]),
      ],
    );
  }
}

String _dates(BuildContext context, UsageRankRange range) {
  final format = DateFormat.MMMd(Localizations.localeOf(context).toString());
  final f = range.first;
  if (range.days == 1) return format.format(f);
  return '${format.format(f)} – ${format.format(DateTime(f.year, f.month, f.day + range.days - 1))}';
}

class _RankRow extends StatelessWidget {
  const _RankRow(this.range, this.row, this.peak, {this.historical = true});
  final UsageRankRange range;
  final UsageRank row;
  final num peak;
  final bool historical;

  @override
  Widget build(BuildContext context) {
    final total = row.traffic.speed;
    final name = row.name;
    return DecorationListItem(
      minVerticalPadding: 11,
      leading: range.group == _appGroup
          ? OwnPackageIcon(
              packageName: name,
              size: 40,
              builder: (context, icon) =>
                  icon ??
                  InsetWell(
                    size: 36,
                    label: name.isEmpty
                        ? '—'
                        : name.characters.first.toUpperCase(),
                    style: AppTextStyle.body.of(context, emphasized: true),
                  ),
            )
          : null,
      onPressed: historical
          ? () => showNestedSheet<void>(
              context,
              builder: (_) => _RankingPage(range, name, name: name),
            )
          : null,
      title: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Tooltip(
              message: name,
              child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
          Text(
            dashboardTraffic(total),
            style: context.listValueStyle.toTabular,
          ),
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 7),
        child: ClipRSuperellipse(
          borderRadius: AppRadius.full,
          child: SizedBox(
            height: 4,
            child: ColoredBox(
              color: SurfaceLevel.inset.colorOf(context.colorScheme),
              child: FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: peak > 0 ? (total / peak).clamp(0.02, 1) : 0,
                child: ColoredBox(color: context.colorScheme.primary),
              ),
            ),
          ),
        ),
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
          final padding = context.listInsets.page(
            top: context.contentTopPadding,
            bottom: context.bottomInset + 20,
          );
          if (widget.name != null) {
            final i = selected;
            final sample = i == null ? data.sum : data.bars[i];
            final f = range.first;
            return ListView(
              padding: padding,
              children: [
                UsageCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 18,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 14,
                    children: [
                      UsageFigures(
                        sum: sample,
                        onlyProxy: range.onlyProxy,
                        caption: i == null
                            ? _dates(context, range)
                            : DateFormat.MMMEd(
                                Localizations.localeOf(context).toString(),
                              ).format(DateTime(f.year, f.month, f.day + i)),
                        style: AppTextStyle.title1,
                        ringSize: 70,
                      ),
                      if (data.bars.length > 1)
                        UsageChart(
                          range: UsageRange(
                            range.days == 7
                                ? UsagePeriod.week
                                : UsagePeriod.month,
                            f,
                          ),
                          bars: data.bars,
                          onlyProxy: range.onlyProxy,
                          selected: selected,
                          wide: false,
                          emptyLabel: l.usageEmpty,
                          onSelect: (v) => setState(() => selected = v),
                        ),
                      if (!range.onlyProxy) UsageSplit(sum: sample),
                      if (data.limited)
                        Text(l.usageLimited, style: context.listCaptionStyle),
                    ],
                  ),
                ),
              ],
            );
          }
          return CustomScrollView(
            key: ValueKey((page, search)),
            slivers: [
              SliverPadding(
                padding: padding,
                sliver: SliverMainAxisGroup(
                  slivers: [
                    SliverToBoxAdapter(
                      child: ListHeader(
                        atTop: true,
                        title: _dates(context, range),
                      ),
                    ),
                    if (rows.isEmpty)
                      SliverToBoxAdapter(child: Center(child: Text(l.noData)))
                    else
                      generateSliverSection<UsageRank>(
                        atTop: true,
                        items: rows,
                        itemBuilder: (row) =>
                            _RankRow(range, row, rows.first.traffic.speed),
                      ),
                    if (data.limited)
                      SliverToBoxAdapter(
                        child: ListFooter(text: l.usageLimited, last: true),
                      ),
                    if (page > 0 || data.more)
                      SliverToBoxAdapter(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            DashboardIconButton(
                              glyph: AppGlyphs.chevronBack,
                              tooltip: l.usagePrevious,
                              onPressed: page == 0
                                  ? null
                                  : () => _load(page - 1),
                            ),
                            Text('${page + 1}'),
                            DashboardIconButton(
                              glyph: AppGlyphs.chevronForward,
                              tooltip: l.usageNext,
                              onPressed: data.more
                                  ? () => _load(page + 1)
                                  : null,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
