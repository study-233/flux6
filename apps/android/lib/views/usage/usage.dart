import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/warp_setup.dart';
import 'package:fl_clash/core/usage.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/profiles/warp_routing.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'usage_details.dart';
import 'usage_polling.dart';

String? usageSetupFailure(BuildContext context, WarpSetupStatus state) {
  final labels = context.appLocalizations;
  return switch (state) {
    WarpSetupStatus.storageFailed => labels.warpStoreFailed,
    WarpSetupStatus.registrationFailed => labels.warpRegisterFailed,
    WarpSetupStatus.profileFailed => labels.warpSetupFailed,
    _ => null,
  };
}

class UsageView extends ConsumerStatefulWidget {
  const UsageView({super.key});

  @override
  ConsumerState<UsageView> createState() => _UsageViewState();
}

class _UsageViewState extends ConsumerState<UsageView>
    with
        WidgetsBindingObserver,
        ActivePollingMixin<UsageView>,
        UsagePolling<UsageView> {
  @override
  late UsagePeriod period = switch (ref.read(appSettingProvider).usagePeriod) {
    'week' => UsagePeriod.week,
    'month' => UsagePeriod.month,
    _ => UsagePeriod.day,
  };

  @override
  int offset = 0;

  void _showRange(UsagePeriod next, int from) {
    if (next != period) {
      ref
          .read(appSettingProvider.notifier)
          .update((s) => s.copyWith(usagePeriod: next.name));
    }
    period = next;
    offset = from;
    reloadUsage();
  }

  @override
  Widget build(BuildContext context) {
    final labels = context.appLocalizations;
    final state = ref.watch(warpSetupProvider);
    final failure = usageSetupFailure(context, state);
    return UsageDetails(
      data: usage,
      period: period,
      offset: offset,
      onlyProxy: onlyProxy,
      onRange: _showRange,
      onRetry: reloadUsage,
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
          : state == WarpSetupStatus.preparing
          ? Text(labels.freev6Preparing)
          : null,
    );
  }
}
