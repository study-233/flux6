import 'dart:async';
import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/warp_setup.dart';
import 'package:fl_clash/core/usage.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/profiles/warp_routing.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../layout.dart';
import '../style.dart';
import 'card.dart';
import 'warp_usage_chart.dart';
import 'warp_usage_details.dart';

class WarpUsageCard extends ConsumerStatefulWidget {
  const WarpUsageCard({super.key}) : _details = false;
  const WarpUsageCard._details() : _details = true;

  final bool _details;

  @override
  ConsumerState<WarpUsageCard> createState() => _WarpUsageCardState();
}

class _WarpUsageCardState extends ConsumerState<WarpUsageCard>
    with WidgetsBindingObserver, ActivePollingMixin<WarpUsageCard> {
  TrafficTimeline? usage;
  late UsagePeriod period = widget._details
      ? switch (ref.read(appSettingProvider).usagePeriod) {
          'week' => UsagePeriod.week,
          'month' => UsagePeriod.month,
          _ => UsagePeriod.day,
        }
      : UsagePeriod.recent;
  int offset = 0;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(initializeDateFormatting());
    ref.listenManual(
      appSettingProvider.select((v) => v.onlyStatisticsProxy),
      (_, _) => _reload(),
    );
    ref.listenManual(initProvider, (_, ready) {
      if (ready) {
        restartPolling();
      } else {
        stopPolling();
        setState(() => failed = true);
      }
    });
  }

  void _reload({UsagePeriod? next, int? from}) {
    if (next != null && next != period) {
      ref
          .read(appSettingProvider.notifier)
          .update((s) => s.copyWith(usagePeriod: next.name));
    }
    setState(() {
      period = next ?? period;
      offset = from ?? offset;
      usage = null;
      failed = false;
    });
    restartPolling();
  }

  @override
  Duration get pollInterval => const Duration(seconds: 5);

  @override
  Future<void> poll(PollGuard isCurrent) async {
    if (!ref.read(initProvider)) return;
    final onlyProxy = ref.read(appSettingProvider).onlyStatisticsProxy;
    try {
      final result = await ref
          .read(coreHandlerProvider)
          .getTrafficTimeline(period, offset, onlyProxy);
      if (!isCurrent()) return;
      setState(() {
        usage = result;
        failed = false;
      });
    } on Exception {
      if (isCurrent() && !failed) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final labels = context.appLocalizations;
    final onlyProxy = ref.watch(
      appSettingProvider.select((v) => v.onlyStatisticsProxy),
    );
    final data = usage;
    final state = ref.watch(warpSetupProvider);
    final failure = switch (state) {
      WarpSetupStatus.storageFailed => labels.warpStoreFailed,
      WarpSetupStatus.registrationFailed => labels.warpRegisterFailed,
      WarpSetupStatus.profileFailed => labels.warpSetupFailed,
      _ => null,
    };
    final preparing = state == WarpSetupStatus.preparing;
    if (widget._details) {
      return WarpUsageDetails(
        data: data,
        period: period,
        offset: offset,
        onlyProxy: onlyProxy,
        onRange: (next, from) => _reload(next: next, from: from),
        onRetry: _reload,
        failed: failed,
        status: failure != null
            ? Wrap(
                alignment: WrapAlignment.center,
                children: [
                  TextButton(
                    onPressed: () =>
                        ref.read(warpSetupProvider.notifier).prepare(),
                    child: Text('$failure · ${labels.retry}'),
                  ),
                  TextButton(
                    onPressed: () =>
                        BaseNavigator.push(context, const WarpRoutingPage()),
                    child: Text(labels.warpRouting),
                  ),
                ],
              )
            : preparing
            ? Text(labels.freev6Preparing)
            : null,
      );
    }
    final status = failure ?? (preparing ? labels.freev6Preparing : null);
    return DashboardCard(
      onTap: () => showSheet<void>(
        context: context,
        builder: (_) => const WarpUsageCard._details(),
      ),
      semanticLabel: labels.trafficUsage,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DashboardCardHeader(
            glyph: AppGlyphs.dataUsage,
            title: labels.trafficUsage,
            chevron: true,
            trailing: [
              if (status != null || failed)
                Tooltip(
                  message: status ?? labels.usageFailed,
                  child: GlyphIcon(
                    failure != null || failed
                        ? AppGlyphs.warning
                        : AppGlyphs.clock,
                    size: 16,
                    color: failure != null || failed
                        ? context.colorScheme.warning
                        : context.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          if (DashboardDensityScope.of(context).isDesktop)
            Expanded(child: _Recent(data, onlyProxy))
          else
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _Recent(data, onlyProxy),
            ),
        ],
      ),
    );
  }
}

class _Recent extends StatelessWidget {
  const _Recent(this.data, this.onlyProxy);
  final TrafficTimeline? data;
  final bool onlyProxy;

  @override
  Widget build(BuildContext context) {
    final labels = context.appLocalizations;
    final scale = DashboardDensityScope.scaleOf(context);
    final today = data?.bars.last.shown(onlyProxy);
    final digits = today?.speed.traffic;
    final amount = Text.rich(
      TextSpan(
        text: digits?.value ?? '—',
        style: DashboardText.figure(context, AppTextStyle.largeTitle),
        children: [
          if (digits != null)
            TextSpan(
              text: ' ${digits.unit}',
              style: DashboardText.unit(context),
            ),
        ],
      ),
      maxLines: 1,
    );
    final caption = Text(labels.ustbToday, style: DashboardText.label(context));
    final month = data?.month;
    final line = Text(
      '${labels.trafficThisMonth}  ${month == null ? '—' : dashboardTraffic(month.speed)}',
      style: DashboardText.label(context),
    );
    return LayoutBuilder(
      builder: (context, room) {
        final stacked = room.hasBoundedHeight && room.maxHeight >= 126 * scale;
        final figures = FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 3,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [amount, caption],
              ),
              line,
            ],
          ),
        );
        final chart = UsageBars(
          data: data,
          period: UsagePeriod.recent,
          onlyProxy: onlyProxy,
        );
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 6),
              Flexible(child: figures),
              const SizedBox(height: 8),
              Expanded(child: chart),
            ],
          );
        }
        return SizedBox(
          height: math.min(room.maxHeight, 74 * scale),
          child: Row(
            spacing: 12,
            children: [
              Expanded(flex: 5, child: figures),
              Expanded(flex: 6, child: chart),
            ],
          ),
        );
      },
    );
  }
}
