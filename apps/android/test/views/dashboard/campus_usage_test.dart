import 'dart:async';

import 'package:fl_clash/core/interface.dart';
import 'package:fl_clash/providers/campus_usage.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/ui.dart' show ThemeMode;
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/widgets/campus_usage.dart';
import 'package:fl_clash/views/dashboard/widgets/card.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets(
    'waits for initialization, refreshes and clears stale readings on failures',
    (tester) async {
      var pending = Completer<CampusUsage?>();
      var requests = 0;
      final container = ProviderContainer(
        overrides: [
          campusUsageProvider.overrideWith((_) {
            requests++;
            return pending.future;
          }),
        ],
      );
      globalState.container = container;
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TestApp(
            locale: Locale('en'),
            child: Center(
              child: SizedBox(width: 310, child: CampusUsageCard()),
            ),
          ),
        ),
      );
      expect(requests, 0);
      expect(find.byType(DashboardSwitch), findsNothing);
      container.read(initProvider.notifier).value = true;
      await tester.pump();
      expect(requests, 1);
      expect(find.text('Loading…'), findsOneWidget);
      pending.complete((ipv4MB: 0, ipv6MB: 1234.56, balanceFen: 850));
      await tester.pumpAndSettle();
      expect(find.text('0.00 MB', findRichText: true), findsOneWidget);
      expect(find.text('1,234.56 MB', findRichText: true), findsOneWidget);
      expect(find.text('¥8.50'), findsOneWidget);

      pending = Completer();
      await tester.tap(find.byType(DashboardIconButton));
      await tester.pump();
      expect(find.text('¥8.50'), findsNothing);
      pending.complete(null);
      await tester.pumpAndSettle();
      expect(
        find.text('Sign in to the USTB network on this device.'),
        findsOneWidget,
      );

      pending = Completer();
      await tester.tap(find.byType(DashboardIconButton));
      await tester.pump();
      pending.completeError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Campus portal unavailable'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'compact dark card shows totals and omits an unavailable balance',
    (tester) async {
      final container = ProviderContainer(
        overrides: [
          initProvider.overrideWithBuild((_, _) => true),
          campusUsageProvider.overrideWith(
            (_) async => (ipv4MB: 256, ipv6MB: 512, balanceFen: null),
          ),
        ],
      );
      globalState.container = container;
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TestApp(
            locale: Locale('zh'),
            themeMode: ThemeMode.dark,
            child: Center(
              child: SizedBox(
                width: 228,
                height: 168,
                child: DashboardDensityScope(
                  density: DashboardDensity.compact,
                  scale: 1,
                  child: CampusUsageCard(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('北科大校园网用量'), findsOneWidget);
      expect(find.text('256.00 MB', findRichText: true), findsOneWidget);
      expect(find.text('512.00 MB', findRichText: true), findsOneWidget);
      expect(find.textContaining('¥'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
