import 'dart:async';

import 'package:fl_clash/common/campus_history.dart';
import 'package:fl_clash/core/controller.dart';
import 'package:fl_clash/core/interface.dart';
import 'package:fl_clash/providers/campus_usage.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/ui.dart' show ThemeMode;
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/widgets/campus_details.dart';
import 'package:fl_clash/views/dashboard/widgets/campus_usage.dart';
import 'package:fl_clash/views/dashboard/widgets/card.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/host_scaffold.dart';
import '../../helpers/test_app.dart';

class _CampusCore extends Mock implements CoreHandlerInterface {}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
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
      pending.complete((
        ipv4MB: 0,
        ipv6MB: 1234.56,
        balanceFen: 850,
        accountKey: 'test',
        updatedAt: DateTime(2026, 12, 1, 12, 17),
      ));
      await tester.pumpAndSettle();
      expect(find.text('0.00 MB', findRichText: true), findsOneWidget);
      expect(find.text('1,234.56 MB', findRichText: true), findsOneWidget);
      expect(find.text('¥8.50'), findsOneWidget);
      expect(find.textContaining('12:17'), findsOneWidget);

      pending = Completer();
      await tester.tap(find.byType(DashboardIconButton));
      await tester.pump();
      expect(find.text('¥8.50'), findsNothing);
      pending.complete(null);
      await tester.pumpAndSettle();
      expect(find.textContaining('No USTB session found'), findsOneWidget);

      pending = Completer();
      await tester.tap(find.byType(DashboardIconButton));
      await tester.pump();
      pending.completeError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Campus portal unavailable'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('recovers a late login and limits offline checks', (
    tester,
  ) async {
    var requests = 0;
    final container = ProviderContainer(
      overrides: [
        initProvider.overrideWithBuild((_, _) => true),
        campusUsageProvider.overrideWith((_) async {
          requests++;
          if (requests == 2) throw StateError('network changing');
          if (requests != 3) return null;
          return (
            ipv4MB: 120,
            ipv6MB: 250,
            balanceFen: null,
            accountKey: 'test',
            updatedAt: DateTime.utc(2026, 12, 1),
          );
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
          child: Center(child: SizedBox(width: 310, child: CampusUsageCard())),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> advance(Duration duration) async {
      await tester.pump(duration);
      await tester.pumpAndSettle();
    }

    expect(requests, 1);
    await advance(const Duration(seconds: 15));
    expect(requests, 2);
    await advance(const Duration(minutes: 1));
    expect(find.text('250.00 MB', findRichText: true), findsOneWidget);
    await advance(const Duration(minutes: 4));
    expect(requests, 3);
    await advance(const Duration(minutes: 1));
    expect(requests, 4);
    expect(find.text('250.00 MB', findRichText: true), findsNothing);
    await advance(const Duration(seconds: 15));
    await advance(const Duration(minutes: 1));
    await advance(const Duration(minutes: 10));
    expect(requests, 6);
    await tester.tap(find.text('USTB network usage'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(CampusDetails),
        matching: find.byTooltip('Refresh campus usage'),
      ),
    );
    await tester.pumpAndSettle();
    expect(requests, 7);
    Navigator.of(tester.element(find.byType(CampusDetails))).pop();
    await tester.pumpAndSettle();
    await advance(const Duration(seconds: 15));
    expect(requests, 8);
    await tester.pumpWidget(const SizedBox.shrink());
    await advance(const Duration(minutes: 1));
    expect(requests, 8);
  });

  testWidgets(
    'a network switch discards the previous session and its late response',
    (tester) async {
      final first = Completer<CampusUsage?>();
      final second = Completer<CampusUsage?>();
      var requests = 0;
      final core = _CampusCore();
      when(
        () => core.getCampusUsage(),
      ).thenAnswer((_) => ++requests == 1 ? first.future : second.future);
      final container = ProviderContainer(
        overrides: [
          initProvider.overrideWithBuild((_, _) => true),
          coreHandlerProvider.overrideWithValue(CoreController.scoped(core)),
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
      expect(requests, 1);
      container.read(routeTrackerProvider.notifier).bumpHostEpoch();
      await tester.pumpAndSettle();
      expect(requests, 2);
      CampusUsage sample(String account, int total) => (
        ipv4MB: total,
        ipv6MB: 0,
        balanceFen: null,
        accountKey: account,
        updatedAt: DateTime.utc(2026, 12, 1),
      );
      second.complete(sample('new', 70));
      await tester.pumpAndSettle();
      first.complete(sample('old', 100));
      await tester.pumpAndSettle();
      expect(find.text('70.00 MB', findRichText: true), findsOneWidget);
      expect(find.text('100.00 MB', findRichText: true), findsNothing);
      final history = await CampusHistory.record(
        sample('new', 75),
        isCurrent: () => true,
      );
      expect(history.days.single.today.v4, 5);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'compact dark card shows totals and omits an unavailable balance',
    (tester) async {
      final container = ProviderContainer(
        overrides: [
          initProvider.overrideWithBuild((_, _) => true),
          campusUsageProvider.overrideWith(
            (_) async => (
              ipv4MB: 256,
              ipv6MB: 512,
              balanceFen: null,
              accountKey: 'test',
              updatedAt: DateTime(2026, 12, 1, 12, 17),
            ),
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

  testWidgets(
    'first reading preserves precise values without inventing changes or an allowance',
    (tester) async {
      final container = ProviderContainer(
        overrides: [
          campusUsageProvider.overrideWith(
            (_) async => (
              ipv4MB: 8231.45,
              ipv6MB: 12938.56,
              balanceFen: null,
              accountKey: null,
              updatedAt: DateTime.utc(2026, 12, 12, 5),
            ),
          ),
        ],
      );
      globalState.container = container;
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TestApp(locale: Locale('zh'), child: CampusDetails()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('8.23 GB', findRichText: true), findsOneWidget);
      expect(find.text('12.94 GB', findRichText: true), findsOneWidget);
      expect(find.text('今日'), findsNothing);
      expect(find.text('本月'), findsNothing);
      expect(find.text('余额'), findsNothing);
      expect(find.text('IPv4 剩余'), findsNothing);
      await tester.longPress(find.text('8.23 GB', findRichText: true));
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.text('8,231.45 MB'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('open trends and edit alerts on a narrow screen', (tester) async {
    const size = Size(360, 780);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await CampusHistory.record((
      ipv4MB: 400,
      ipv6MB: 210,
      balanceFen: 0,
      accountKey: 'test',
      updatedAt: DateTime.utc(2026, 11, 29, 2),
    ), isCurrent: () => true);
    var calls = 0;
    final container = ProviderContainer(
      overrides: [
        initProvider.overrideWithBuild((_, _) => true),
        campusUsageProvider.overrideWith(
          (_) async => (
            ipv4MB: 900 + calls++,
            ipv6MB: 330,
            balanceFen: 500,
            accountKey: 'test',
            updatedAt: DateTime.utc(2026, 12, 1, 4, calls),
          ),
        ),
      ],
    );
    globalState.container = container;
    addTearDown(container.dispose);
    container.read(viewSizeProvider.notifier).value = size;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TestApp(
          locale: Locale('en'),
          child: HostScaffold(
            body: SizedBox(width: 320, child: CampusUsageCard()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(calls, 1);
    await tester.pump(const Duration(minutes: 5));
    await tester.pumpAndSettle();
    expect(calls, 2);
    await tester.tap(find.text('USTB network usage'));
    await tester.pumpAndSettle();
    expect(find.text('+1 MB'), findsNWidgets(2));
    expect(find.text('901 MB', findRichText: true), findsOneWidget);
    await tester.tap(find.text('29'));
    await tester.pumpAndSettle();
    expect(find.text('11-29'), findsOneWidget);
    expect(find.text('400 MB', findRichText: true), findsOneWidget);
    expect(find.text('210 MB', findRichText: true), findsOneWidget);
    expect(find.text('Day'), findsNothing);
    expect(find.text('Month'), findsNothing);
    final from = tester.getCenter(find.text('29'));
    final to = tester.getCenter(find.text('30'));
    await tester.dragFrom(from, to - from);
    await tester.pumpAndSettle();
    expect(find.text('No data'), findsOneWidget);
    expect(find.text('400 MB', findRichText: true), findsNothing);
    await tester.tap(find.text('30 days'));
    await tester.pumpAndSettle();
    expect(find.text('11-02'), findsOneWidget);
    expect(find.text('901 MB', findRichText: true), findsOneWidget);
    await tester.tap(find.byTooltip('Usage alerts'));
    await tester.pumpAndSettle();
    final fields = find.byType(EditableText);
    expect(fields, findsNWidgets(3));
    await tester.enterText(fields.at(0), '1000');
    await tester.enterText(fields.at(1), '2000');
    await tester.enterText(fields.at(2), '5.50');
    await tester.tap(find.byTooltip('Save'));
    await tester.pumpAndSettle();
    expect(find.textContaining('positive whole MB'), findsOneWidget);
    await tester.enterText(fields.at(1), '800');
    await tester.tap(find.byTooltip('Save'));
    await tester.pumpAndSettle();
    expect((await CampusLimits.load()).lowBalanceFen, 550);
    expect(find.text('90%'), findsOneWidget);
    expect(find.text('99 MB', findRichText: true), findsOneWidget);
    expect(find.byTooltip('Low campus balance'), findsOneWidget);
    await tester.longPress(find.text('90%'));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.textContaining('IPv4 warning level reached'), findsOneWidget);
    expect(find.textContaining('901.00 MB / 1,000.00 MB'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
