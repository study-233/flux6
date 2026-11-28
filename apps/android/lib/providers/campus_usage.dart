import 'package:fl_clash/core/interface.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core.dart';
import 'route_state.dart';

final campusUsageProvider = FutureProvider.autoDispose<CampusUsage?>((ref) {
  ref.watch(routeTrackerProvider.select((s) => (s.hostEpoch, s.resumes)));
  return ref.watch(coreHandlerProvider).getCampusUsage();
}, retry: (_, _) => null);
