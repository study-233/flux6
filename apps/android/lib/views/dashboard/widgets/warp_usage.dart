import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/warp_setup.dart';
import 'package:fl_clash/core/usage.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/usage/usage.dart';
import 'package:fl_clash/views/usage/usage_chart.dart';
import 'package:fl_clash/views/usage/usage_polling.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../layout.dart';
import '../style.dart';
import 'card.dart';

class WarpUsageCard extends ConsumerStatefulWidget {
  const WarpUsageCard({super.key});

  @override
  ConsumerState<WarpUsageCard> createState() => _WarpUsageCardState();
}

class _WarpUsageCardState extends ConsumerState<WarpUsageCard>
    with
        WidgetsBindingObserver,
        ActivePollingMixin<WarpUsageCard>,
        UsagePolling<WarpUsageCard> {
  @override
  UsagePeriod get period => UsagePeriod.recent;

  void _openUsage() {
    if (context.isMobileView) {
      BaseNavigator.push(context, const UsageView());
    } else {
      ref.read(currentPageLabelProvider.notifier).toPage(PageLabel.usage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final labels = context.appLocalizations;
    final state = ref.watch(warpSetupProvider);
    final failure = usageSetupFailure(context, state);
    final status =
        failure ??
        (state == WarpSetupStatus.preparing ? labels.freev6Preparing : null);
    return DashboardCard(
      onTap: _openUsage,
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
            Expanded(child: _Recent(usage, onlyProxy))
          else
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _Recent(usage, onlyProxy),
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
        final chart = _RecentBars(data, onlyProxy);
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

class _RecentBars extends StatelessWidget {
  const _RecentBars(this.data, this.onlyProxy);
  final TrafficTimeline? data;
  final bool onlyProxy;

  @override
  Widget build(BuildContext context) {
    final bars = data?.bars;
    final peak =
        bars?.fold<num>(
          0,
          (p, bar) => math.max(p, bar.shown(onlyProxy).speed),
        ) ??
        0;
    final colors = DashboardColors.of(context);
    final first = data?.first;
    final labels = context.appLocalizations;
    return LayoutBuilder(
      builder: (context, room) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final axis = math.min(room.maxHeight, 21 * scale);
        final height = room.maxHeight - axis;
        final slot = room.maxWidth / 7;
        return Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: () {
                  final day = first == null
                      ? null
                      : DateTime(first.year, first.month, first.day + i);
                  final bar = bars?[i];
                  final amount = bar?.shown(onlyProxy).speed ?? 0;
                  final label = day == null
                      ? ''
                      : i == 6 && slot >= 34 * scale
                      ? labels.ustbToday
                      : '${day.day}';
                  return Semantics(
                    label: label,
                    value: bar == null
                        ? labels.noData
                        : dashboardTraffic(amount),
                    excludeSemantics: true,
                    child: Column(
                      children: [
                        Expanded(
                          child: UsageBar(
                            total: amount,
                            proxied: bar?.proxied ?? 0,
                            height: height,
                            peak: peak,
                            maxWidth: math.min(36, slot * 0.62),
                            proxy: context.colorScheme.primary,
                            direct: amount == 0 ? colors.track : colors.series2,
                            emptyHeight: math.min(height, 3),
                          ),
                        ),
                        SizedBox(
                          height: axis,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                label,
                                maxLines: 1,
                                style: DashboardText.label(context),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }(),
              ),
          ],
        );
      },
    );
  }
}
