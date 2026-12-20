import 'dart:async';

import 'package:fl_clash/core/usage.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

mixin UsagePolling<T extends ConsumerStatefulWidget>
    on ConsumerState<T>, WidgetsBindingObserver, ActivePollingMixin<T> {
  UsagePeriod get period;
  int get offset => 0;

  TrafficTimeline? usage;
  bool failed = false;

  bool get onlyProxy =>
      ref.watch(appSettingProvider.select((v) => v.onlyStatisticsProxy));

  @override
  void initState() {
    super.initState();
    unawaited(initializeDateFormatting());
    ref.listenManual(
      appSettingProvider.select((v) => v.onlyStatisticsProxy),
      (_, _) => reloadUsage(),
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

  void reloadUsage() {
    setState(() {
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
}
