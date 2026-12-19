import 'dart:io';
import 'dart:math';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/method.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/providers/core.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'card.dart';
import 'traffic_beat.dart';

@immutable
class MemorySnapshot {
  const MemorySnapshot({
    this.app = 0,
    this.coreTotal = 0,
    this.core,
    this.coreInProcess = false,
  });

  final int app;
  final int coreTotal;
  final CoreMemoryStats? core;
  final bool coreInProcess;

  int get total => app + coreTotal;

  int get coreOther => max(0, coreTotal - (core?.runtimeTotal ?? 0));

  /// On Android the Core shares the app process, so its runtime accounting is
  /// carved out of the process RSS instead of added on top of it.
  static MemorySnapshot resolve({
    required int rss,
    required CoreMemoryStats? core,
    required bool coreInProcess,
  }) {
    if (core == null) {
      return MemorySnapshot(app: rss, coreInProcess: coreInProcess);
    }
    if (coreInProcess) {
      final runtime = core.runtimeTotal;
      return MemorySnapshot(
        app: max(0, rss - runtime),
        coreTotal: runtime,
        core: core,
        coreInProcess: true,
      );
    }
    return MemorySnapshot(app: rss, coreTotal: core.rss, core: core);
  }
}

class MemoryHistory {
  var _samples = FixedList<double>(60);

  void record(MemorySnapshot snapshot) {
    _samples = _samples.append(snapshot.total.toDouble());
  }

  int get peak =>
      _samples.list.fold(0, (value, sample) => max(value, sample.toInt()));
}

class _MemoryTrend extends StatelessWidget {
  const _MemoryTrend(this.history);

  final MemoryHistory history;

  @override
  Widget build(BuildContext context) {
    final samples = history._samples;
    final capacity = max(6, samples.length);
    if (samples.length == 0) {
      return const SizedBox.shrink();
    }
    // A blank chart prefix would imply the process grew from zero.
    return LineChart(
      values: [
        ...List.filled(capacity + 5 - samples.length, samples[0]),
        ...samples.list,
      ],
      revision: samples.revision,
      capacity: capacity,
      minScale: 1,
      baselineRatio: 1,
      color: context.colorScheme.primary,
    );
  }
}

typedef MemoryReader = Future<MemorySnapshot> Function();

Future<MemorySnapshot?> _readMemory(WidgetRef ref, MemoryReader? reader) async {
  try {
    return reader != null ? await reader() : await _readSnapshot(ref);
  } catch (error) {
    commonPrint.log(
      'updateMemory error: $error',
      logLevel: coreFailureLogLevel(error),
    );
    return null;
  }
}

Future<MemorySnapshot> _readSnapshot(WidgetRef ref) async {
  final rss = ProcessInfo.currentRss;
  final coreConnected = ref.read(coreStatusProvider) == CoreStatus.connected;
  final core = coreConnected
      ? await ref.read(coreHandlerProvider).getMemoryStats()
      : null;
  return MemorySnapshot.resolve(
    rss: rss,
    core: core,
    coreInProcess: system.isAndroid,
  );
}

class MemoryInfo extends ConsumerStatefulWidget {
  final MemoryReader? memoryReader;

  const MemoryInfo({super.key, @visibleForTesting this.memoryReader});

  @override
  ConsumerState<MemoryInfo> createState() => _MemoryInfoState();
}

class _MemoryInfoState extends ConsumerState<MemoryInfo>
    with
        WidgetsBindingObserver,
        ActivePollingMixin<MemoryInfo>,
        TrafficBeatMixin<MemoryInfo> {
  final _memoryStateNotifier = ValueNotifier<MemorySnapshot>(
    const MemorySnapshot(),
  );
  final _history = MemoryHistory();
  var _detailOpen = false;

  @override
  Duration get pollInterval => const Duration(seconds: 2);

  @override
  bool get canPoll => super.canPoll && !_detailOpen;

  @override
  void dispose() {
    _memoryStateNotifier.dispose();
    super.dispose();
  }

  @override
  Future<void> poll(PollGuard isCurrent) async {
    final memory = await _readMemory(ref, widget.memoryReader);
    if (memory == null || !isCurrent()) {
      return;
    }
    showOnBeat(() {
      if (!isCurrent()) {
        return;
      }
      _history.record(memory);
      _memoryStateNotifier.value = memory;
    });
  }

  // The sheet outlives the card when a resize swaps the dashboard layout, so it
  // reads on its own and the card rests until it closes.
  Future<void> _showDetail() async {
    if (_detailOpen) {
      return;
    }
    _detailOpen = true;
    stopPolling();
    await showNestedSheet(
      context,
      builder: (_) => MemoryDetailSheet(
        initial: _memoryStateNotifier.value,
        history: _history,
        memoryReader: widget.memoryReader,
      ),
    );
    if (!mounted) {
      return;
    }
    _detailOpen = false;
    restartPolling();
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final density = DashboardDensityScope.of(context);
    final mobile = !density.isDesktop;
    final summary = ValueListenableBuilder(
      valueListenable: _memoryStateNotifier,
      builder: (_, memory, _) =>
          _MemorySummary(memory: memory, density: density, history: _history),
    );
    return DashboardCard(
      semanticLabel: appLocalizations.memoryInfo,
      onTap: mobile ? _showDetail : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: mobile ? MainAxisSize.min : MainAxisSize.max,
        children: [
          DashboardCardHeader(
            glyph: AppGlyphs.memory,
            title: appLocalizations.memoryInfo,
            chevron: mobile,
            trailing: [
              if (!mobile)
                Transform.translate(
                  offset: const Offset(8, 0),
                  child: DashboardIconButton(
                    glyph: AppGlyphs.chevronForward,
                    tooltip: appLocalizations.details(
                      appLocalizations.memoryInfo,
                    ),
                    onPressed: _showDetail,
                  ),
                ),
            ],
          ),
          SizedBox(
            height: mobile
                ? 12
                : density.isCompact
                ? 4
                : 6,
          ),
          if (mobile) summary else Expanded(child: summary),
        ],
      ),
    );
  }
}

class _MemorySummary extends StatelessWidget {
  const _MemorySummary({
    required this.memory,
    required this.density,
    required this.history,
  });

  final MemoryHistory history;

  final MemorySnapshot memory;
  final DashboardDensity density;

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final colorScheme = context.colorScheme;
    final mobile = !density.isDesktop;
    final compact = density.isCompact;
    final total = memory.total.traffic;
    final figure = mobile ? AppTextStyle.title1 : AppTextStyle.title2;
    final parts = [
      (
        label: appLocalizations.app,
        bytes: memory.app,
        color: colorScheme.primary,
      ),
      (
        label: appLocalizations.core,
        bytes: memory.coreTotal,
        color: DashboardColors.of(context).series2,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: mobile ? MainAxisSize.min : MainAxisSize.max,
      children: [
        Row(
          spacing: 12,
          children: [
            Flexible(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: total.value,
                      style: DashboardText.figure(context, figure),
                    ),
                    TextSpan(
                      text: ' ${total.unit}',
                      style: DashboardText.unit(context, AppTextStyle.footnote),
                    ),
                  ],
                ),
                maxLines: 1,
              ),
            ),
            Expanded(child: SizedBox(height: 22, child: _MemoryTrend(history))),
          ],
        ),
        if (mobile) const SizedBox(height: 14) else const Spacer(),
        ProportionBar(
          segments: [
            for (final part in parts) (value: part.bytes, color: part.color),
          ],
        ),
        SizedBox(height: compact ? 8 : 10),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            for (final part in parts)
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  DecoratedBox(
                    decoration: ShapeDecoration(
                      color: part.color,
                      shape: AppShape.circle,
                    ),
                    child: const SizedBox.square(dimension: 8),
                  ),
                  Text(part.label, style: DashboardText.label(context)),
                  Text(
                    '${part.bytes.traffic.value} ${part.bytes.traffic.unit}',
                    style: AppTextStyle.footnote
                        .of(context, emphasized: true)
                        .toTabular,
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class MemoryDetailSheet extends ConsumerStatefulWidget {
  const MemoryDetailSheet({
    super.key,
    required this.initial,
    this.history,
    @visibleForTesting this.memoryReader,
  });

  final MemorySnapshot initial;
  final MemoryHistory? history;
  final MemoryReader? memoryReader;

  @override
  ConsumerState<MemoryDetailSheet> createState() => _MemoryDetailSheetState();
}

class _MemoryDetailSheetState extends ConsumerState<MemoryDetailSheet>
    with WidgetsBindingObserver, ActivePollingMixin<MemoryDetailSheet> {
  static const _minReleaseFeedback = Duration(milliseconds: 500);

  late MemorySnapshot _snapshot = widget.initial;
  late final _history =
      widget.history ?? (MemoryHistory()..record(widget.initial));
  int _readEpoch = 0;
  bool _isReleasing = false;

  @override
  Duration get pollInterval => const Duration(seconds: 2);

  @override
  Future<void> poll(PollGuard isCurrent) async {
    if (_isReleasing) {
      return;
    }
    final epoch = _readEpoch;
    final memory = await _readMemory(ref, widget.memoryReader);
    if (memory == null || !isCurrent() || epoch != _readEpoch) {
      return;
    }
    _update(memory);
  }

  void _update(MemorySnapshot memory) {
    _history.record(memory);
    setState(() => _snapshot = memory);
  }

  /// Resolves to the bytes freed.
  Future<int> _release() async {
    _readEpoch++;
    final before = _snapshot.total;
    await ref.read(coreHandlerProvider).forceGc();
    if (!mounted) {
      return 0;
    }
    final memory = await _readMemory(ref, widget.memoryReader);
    if (memory == null || !mounted) {
      return 0;
    }
    _update(memory);
    return max(0, before - memory.total);
  }

  Future<void> _handleRelease() async {
    if (_isReleasing) {
      return;
    }
    setState(() => _isReleasing = true);
    final appLocalizations = context.appLocalizations;
    String message;
    var level = BannerLevel.success;
    try {
      final (freed, _) = await (
        _release(),
        Future<void>.delayed(_minReleaseFeedback),
      ).wait;
      message = freed > 0
          ? appLocalizations.memoryReleasedSize(freed.traffic.show)
          : appLocalizations.memoryReleased;
    } catch (error) {
      commonPrint.log(
        'releaseMemory error: $error',
        logLevel: coreFailureLogLevel(error),
      );
      message = appLocalizations.releaseMemoryFailed;
      level = BannerLevel.error;
    }
    if (!mounted) {
      return;
    }
    setState(() => _isReleasing = false);
    dialogs.showBanner(message, level: level);
  }

  List<Widget> _appItems(
    AppLocalizations appLocalizations,
    MemorySnapshot snapshot,
  ) {
    return [
      _MemoryRow(
        label: appLocalizations.memoryAppResident,
        bytes: snapshot.app,
        total: snapshot.app,
      ),
    ];
  }

  List<Widget> _coreItems(
    AppLocalizations appLocalizations,
    MemorySnapshot snapshot,
  ) {
    final core = snapshot.core;
    if (core == null) {
      return [ListItem(title: Text(appLocalizations.memoryCoreNotRunning))];
    }
    final total = snapshot.coreTotal;
    return [
      _MemoryRow(
        label: appLocalizations.memoryCoreHeapInuse,
        bytes: core.heapInuse,
        total: total,
      ),
      _MemoryRow(
        label: appLocalizations.memoryCoreHeapIdle,
        bytes: core.heapIdle,
        total: total,
      ),
      _MemoryRow(
        label: appLocalizations.memoryCoreStack,
        bytes: core.stackInuse,
        total: total,
      ),
      _MemoryRow(
        label: appLocalizations.memoryCoreRuntime,
        bytes: core.runtimeOther,
        total: total,
      ),
      if (snapshot.coreOther > 0)
        _MemoryRow(
          label: appLocalizations.other,
          bytes: snapshot.coreOther,
          total: total,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    return Scaffold(
      title: appLocalizations.memoryInfo,
      actions: [
        AppBarActionButton(
          data: IconButtonData(
            glyph: AppGlyphs.broom,
            tooltip: appLocalizations.releaseMemory,
            isLoading: _isReleasing,
            onPressed: _handleRelease,
          ),
        ),
      ],
      body: ListView(
        padding: context.listInsets.page().copyWith(
          top: context.contentTopPadding,
          bottom: 20 + context.bottomInset,
        ),
        children: [
          _MemoryOverview(snapshot: _snapshot),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  children: [
                    Text(
                      appLocalizations.memoryTrend,
                      style: DashboardText.label(context),
                    ),
                    Text(
                      appLocalizations.trafficPeak(_history.peak.traffic.show),
                      style: AppTextStyle.footnote.of(context).toTabular,
                    ),
                  ],
                ),
                SizedBox(height: 72, child: _MemoryTrend(_history)),
              ],
            ),
          ),
          _MemorySection(
            title: _snapshot.coreInProcess
                ? appLocalizations.memoryAppShared
                : appLocalizations.app,
            bytes: _snapshot.app,
            items: _appItems(appLocalizations, _snapshot),
          ),
          _MemorySection(
            title: appLocalizations.core,
            bytes: _snapshot.coreTotal,
            contentKey: ValueKey(_snapshot.core != null),
            items: _coreItems(appLocalizations, _snapshot),
          ),
        ],
      ),
    );
  }
}

class _MemorySection extends StatelessWidget {
  const _MemorySection({
    required this.title,
    required this.bytes,
    required this.items,
    this.contentKey,
  });

  final String title;
  final int bytes;
  final List<Widget> items;

  /// A change cross-fades the rows instead of swapping them in place.
  final Key? contentKey;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ListHeader(
          title: title,
          trailing: Text(
            bytes.traffic.show,
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: context.colorScheme.onSurfaceVariant),
          ),
        ),
        AnimatedSize(
          alignment: Alignment.topCenter,
          duration: context.motionDuration(commonDuration),
          curve: Easing.standard,
          child: FadeThroughBox(
            alignment: Alignment.topCenter,
            child: KeyedSubtree(key: contentKey, child: generateGroup(items)),
          ),
        ),
      ],
    );
  }
}

class _MemoryOverview extends StatelessWidget {
  const _MemoryOverview({required this.snapshot});

  final MemorySnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final colorScheme = context.colorScheme;
    final total = snapshot.total.traffic;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: context.listInsets.leading,
      ).copyWith(top: infoSectionContentGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            appLocalizations.total,
            style: AppTextStyle.headline
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                total.value,
                style: AppTextStyle.title1
                    .of(context, emphasized: true)
                    .copyWith(color: colorScheme.onSurface),
              ),
              const SizedBox(width: 6),
              Text(
                total.unit,
                style: AppTextStyle.headline
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ProportionBar(
            segments: [
              (value: snapshot.app, color: colorScheme.primary),
              (
                value: snapshot.coreTotal,
                color: DashboardColors.of(context).series2,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            snapshot.coreInProcess
                ? appLocalizations.memoryEstimateSharedDesc
                : appLocalizations.memoryEstimateDesc,
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _MemoryRow extends StatelessWidget {
  const _MemoryRow({
    required this.label,
    required this.bytes,
    required this.total,
  });

  final String label;
  final int bytes;
  final int total;

  @override
  Widget build(BuildContext context) {
    final percent = total == 0 ? 0 : bytes * 100 / total;
    return ListItem(
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: 20,
        children: [
          Flexible(child: Text(label)),
          Text(
            '${percent.fixed(decimals: 1)}%',
            style: AppTextStyle.subheadline
                .of(context)
                .copyWith(color: context.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
