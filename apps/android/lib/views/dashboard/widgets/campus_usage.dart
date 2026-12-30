import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/interface.dart';
import 'package:fl_clash/providers/campus_usage.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../style.dart';
import 'campus_details.dart';
import 'card.dart';

class CampusUsageCard extends ConsumerStatefulWidget {
  const CampusUsageCard({super.key});

  @override
  ConsumerState<CampusUsageCard> createState() => _CampusUsageCardState();
}

class _CampusUsageCardState extends ConsumerState<CampusUsageCard>
    with WidgetsBindingObserver, ActivePollingMixin<CampusUsageCard> {
  static const _retryDelays = [Duration(seconds: 15), Duration(minutes: 1)];
  int _misses = 0;

  @override
  Duration get pollInterval => _misses > 0 && _misses <= _retryDelays.length
      ? _retryDelays[_misses - 1]
      : const Duration(minutes: 5);

  @override
  bool get pollOnStart => false;

  @override
  Future<void> poll(PollGuard isCurrent) async {
    if (!ref.read(initProvider)) return;
    final state = ref.read(campusUsageProvider);
    if (!state.isLoading && _misses <= _retryDelays.length) {
      // Keep timer reloads distinct from manual refreshes on either screen.
      ref.invalidate(campusUsageProvider, asReload: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final labels = context.appLocalizations;
    final ready = ref.watch(initProvider);
    final state = ready ? ref.watch(campusUsageProvider) : null;
    final loading = state == null || state.isLoading;
    final usage = loading ? null : state.asData?.value;
    final numbers = NumberFormat('#,##0.00', labels.localeName);
    if (ready) {
      ref.watch(campusHistoryProvider);
      ref.listen(
        routeTrackerProvider.select(
          (route) => (route.hostEpoch, route.resumes),
        ),
        (_, _) => _misses = 0,
      );
      // Authentication can finish after the first check on a new network.
      ref.listen(campusUsageProvider, (_, next) {
        if (next.isRefreshing) _misses = 0;
        if (next.isLoading) return;
        _misses = next.asData?.value == null ? _misses + 1 : 0;
        if (_misses > _retryDelays.length) {
          stopPolling();
        } else {
          restartPolling();
        }
      });
    }
    final limits = ref.watch(campusLimitsProvider).asData?.value;
    final warning = usage != null && limits?.warnUsage(usage) == true;
    final low = usage != null && limits?.warnBalance(usage) == true;
    final v4Color = warning
        ? context.colorScheme.warning
        : context.colorScheme.primary;
    final v6Color = DashboardColors.of(context).series2;
    final balance = usage?.balanceFen;
    return DashboardCard(
      semanticLabel: labels.ustbUsage,
      onTap: !ready
          ? null
          : () => showSheet<void>(
              context: context,
              props: SheetProps(detents: [snapSheetDetents.last]),
              builder: (_) => const CampusDetails(),
            ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: 6,
        children: [
          WidthBuilder(
            builder: (context, width) => DashboardCardHeader(
              glyph: width < 236 && (warning || low) ? null : AppGlyphs.wifi,
              title: labels.ustbUsage,
              chevron: width >= 236,
              trailing: [
                if (warning || low)
                  Tooltip(
                    message: [
                      if (warning)
                        limits!.overQuota(usage)
                            ? labels.ustbExceeded
                            : labels.ustbWarning,
                      if (low) labels.ustbLow,
                    ].join(' · '),
                    child: GlyphIcon(
                      AppGlyphs.warning,
                      size: 16,
                      color: context.colorScheme.warning,
                    ),
                  ),
                if (!loading)
                  DashboardIconButton(
                    glyph: AppGlyphs.refresh,
                    tooltip: labels.ustbRefresh,
                    onPressed: () => ref.invalidate(campusUsageProvider),
                  ),
              ],
            ),
          ),
          if (usage == null)
            Text(
              loading
                  ? labels.loading
                  : state.hasError
                  ? labels.ustbUnavailable
                  : labels.ustbSignIn,
              style: DashboardText.label(context),
            )
          else ...[
            Column(
              spacing: 4,
              children: [
                _UsageRow('IPv4', numbers.format(usage.ipv4MB), v4Color),
                _UsageRow('IPv6', numbers.format(usage.ipv6MB), v6Color),
              ],
            ),
            if (usage.ipv4MB > 0 || usage.ipv6MB > 0)
              ClipRSuperellipse(
                borderRadius: BorderRadius.circular(3),
                child: SizedBox(
                  height: 5,
                  child: ColoredBox(
                    color: v6Color,
                    child: FractionallySizedBox(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: usage.ipv4MB / (usage.ipv4MB + usage.ipv6MB),
                      child: ColoredBox(color: v4Color),
                    ),
                  ),
                ),
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(child: _Timestamp(usage)),
                if (balance != null)
                  Flexible(
                    child: Text(
                      '¥${numbers.format(balance / 100)}',
                      style: DashboardText.unit(context, AppTextStyle.footnote)
                          .copyWith(
                            color: low ? context.colorScheme.warning : null,
                          ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Timestamp extends StatelessWidget {
  const _Timestamp(this.usage);
  final CampusUsage usage;

  @override
  Widget build(BuildContext context) {
    final labels = context.appLocalizations;
    final time = usage.updatedAt.showTime.substring(0, 5);
    return Tooltip(
      message: labels.profileUpdatedAt(usage.updatedAt.showFull),
      child: Text(
        labels.profileUpdatedAt(time),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: DashboardText.label(context),
      ),
    );
  }
}

class _UsageRow extends StatelessWidget {
  const _UsageRow(this.protocol, this.amount, this.color);
  final String protocol, amount;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 6,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: const SizedBox.square(dimension: 7),
      ),
      Text(protocol, style: DashboardText.label(context)),
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerEnd,
          child: Text.rich(
            TextSpan(
              text: amount,
              style: DashboardText.figure(context, AppTextStyle.title3),
              children: [
                TextSpan(
                  text: ' MB',
                  style: DashboardText.unit(context, AppTextStyle.caption1),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}
