import 'package:fl_clash/common/campus_history.dart';
import 'package:fl_clash/core/interface.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core.dart';
import 'route_state.dart';

final campusUsageProvider = FutureProvider.autoDispose<CampusUsage?>((ref) {
  ref.watch(routeTrackerProvider.select((s) => (s.hostEpoch, s.resumes)));
  return ref.watch(coreHandlerProvider).getCampusUsage();
}, retry: (_, _) => null);

final campusLimitsProvider = FutureProvider<CampusLimits>(
  (_) => CampusLimits.load(),
  retry: (_, _) => null,
);

final campusHistoryProvider = FutureProvider.autoDispose<CampusHistory?>((
  ref,
) async {
  final state = ref.watch(campusUsageProvider);
  final usage = state.asData?.value;
  if (state.isLoading || usage == null) return null;
  return CampusHistory.record(usage, isCurrent: () => ref.mounted);
}, retry: (_, _) => null);
