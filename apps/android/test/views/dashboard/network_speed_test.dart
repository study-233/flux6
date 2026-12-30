import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/warp_setup.dart';
import 'package:fl_clash/core/controller.dart';
import 'package:fl_clash/core/interface.dart';
import 'package:fl_clash/core/usage.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/pages/home.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/dashboard/widgets/traffic.dart';
import 'package:fl_clash/views/dashboard/widgets/warp_usage.dart';
import 'package:fl_clash/views/navigation.dart';
import 'package:fl_clash/views/tools.dart';
import 'package:fl_clash/views/usage/usage.dart';
import 'package:fl_clash/views/usage/usage_chart.dart';
import 'package:fl_clash/views/usage/usage_details.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/host_scaffold.dart';
import '../../helpers/test_app.dart';
import '../../helpers/test_profiles.dart';

class _MockCore extends Mock implements CoreHandlerInterface {}

const _size = Size(400, 800);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MockCore core;
  late ProviderContainer container;

  setUp(() {
    core = _MockCore();
    container = ProviderContainer(
      overrides: [
        profilesProvider.overrideWith(TestProfiles.new),
        packageIconSourceProvider.overrideWithValue(null),
        warpSetupProvider.overrideWithBuild((_, _) => WarpSetupStatus.ready),
        coreHandlerProvider.overrideWithValue(CoreController.scoped(core)),
        coreStatusProvider.overrideWithBuild((_, _) => CoreStatus.connected),
      ],
    );
    globalState.container = container;
  });

  tearDown(() => container.dispose());

  Future<void> pumpCard(
    WidgetTester tester,
    Widget card, {
    Size size = _size,
  }) async {
    container.read(viewSizeProvider.notifier).value = size;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          child: HostScaffold(body: ListView(children: [card])),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> teardownCard(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  }

  void addTraffic(Traffic traffic) =>
      container.read(trafficsProvider.notifier).addTraffic(traffic);

  Finder tileOf(String label) => find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate(
      (widget) => widget.runtimeType.toString() == '_SpeedTile',
    ),
  );

  TrafficTimeline timeline(
    UsagePeriod period, {
    int offset = 0,
    int bytes = 1024,
    int keep = 0,
    List<List<UsageRank>> ranks = const [
      [],
      [(name: 'example.test', traffic: Traffic(down: 100))],
      [],
    ],
  }) {
    final count = switch (period) {
      UsagePeriod.day => 24,
      UsagePeriod.month => 31,
      _ => 7,
    };
    final sample = UsageSlice(
      Traffic(up: bytes, down: bytes * 3),
      Traffic(down: bytes * 3),
    );
    return TrafficTimeline(
      first: DateTime(2026, 12, 1 - offset),
      bars: [
        for (var i = 0; i < count; i++)
          i == count - 1 ? sample : const UsageSlice(Traffic(), Traffic()),
      ],
      sum: sample,
      month: Traffic(down: bytes * 6),
      total: Traffic(up: bytes, down: bytes * 8),
      earlier: offset == 0,
      keep: keep,
      ranks: ranks,
    );
  }

  setUpAll(() => registerFallbackValue(UsagePeriod.recent));

  Future<void> pumpTools(WidgetTester tester, Size size) async {
    navigationPort = navigation;
    addTearDown(() => navigationPort = null);
    when(() => core.getTrafficTimeline(any(), any(), any())).thenAnswer(
      (call) async => timeline(
        call.positionalArguments.first as UsagePeriod,
        keep: 7,
        ranks: const [
          [(name: 'Reader', traffic: Traffic(down: 100))],
          [(name: 'example.test', traffic: Traffic(down: 100))],
          [(name: 'West', traffic: Traffic(down: 100))],
        ],
      ),
    );
    container.read(initProvider.notifier).value = true;
    container.read(viewSizeProvider.notifier).value = size;
    container.read(currentPageLabelProvider.notifier).toPage(PageLabel.tools);
    container
        .read(appSettingProvider.notifier)
        .update((s) => s.copyWith(dashboardWidgets: [], usagePeriod: 'week'));
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TestApp(child: HomePage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('phone tools opens a full usage page without a dashboard card', (
    tester,
  ) async {
    await pumpTools(tester, _size);
    final entry = find.descendant(
      of: find.byType(ToolsView),
      matching: find.text('Traffic usage'),
    );
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(UsageView)), _size);
    expect(
      tester.widget<UsageBars>(find.byType(UsageBars)).range.period,
      UsagePeriod.week,
    );
    verifyNever(
      () => core.getTrafficTimeline(UsagePeriod.recent, any(), any()),
    );
    await tester.drag(find.byType(UsageBars), const Offset(0, -390));
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.text('All apps')).dy,
      lessThan(tester.getTopLeft(find.text('Domains')).dy),
    );
    expect(
      tester.getBottomLeft(find.text('All domains')).dy,
      lessThan(tester.getTopLeft(find.text('Nodes')).dy),
    );
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(entry, findsOneWidget);
    expect(find.byType(UsageView), findsNothing);
    await teardownCard(tester);
  });

  testWidgets('desktop usage lives in the sidebar and pauses off screen', (
    tester,
  ) async {
    await pumpTools(tester, const Size(1280, 850));
    Finder sidebarItem(String label) => find.descendant(
      of: find.byType(NavigationSidebar),
      matching: find.text(label),
    );
    expect(find.text('Traffic usage'), findsOneWidget);
    await tester.tap(sidebarItem('Traffic usage'));
    await tester.pumpAndSettle();
    expect(container.read(shownPageLabelProvider), PageLabel.usage);
    expect(find.byType(NavigationSidebar), findsOneWidget);
    final chart = find.byType(UsageBars);
    expect(
      tester.getTopLeft(chart).dx,
      greaterThan(tester.getTopRight(find.byType(UsageRing)).dx),
    );
    expect(
      tester.getTopRight(find.text('Reader')).dx,
      lessThan(tester.getTopLeft(find.text('example.test')).dx),
    );
    expect(
      tester.getTopRight(find.text('example.test')).dx,
      lessThan(tester.getTopLeft(find.text('West')).dx),
    );
    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    await tester.tap(sidebarItem('Tools'));
    await tester.pumpAndSettle();
    clearInteractions(core);
    await tester.pump(const Duration(seconds: 6));
    verifyNever(() => core.getTrafficTimeline(any(), any(), any()));
    await tester.tap(sidebarItem('Traffic usage'));
    await tester.pumpAndSettle();
    verify(
      () => core.getTrafficTimeline(UsagePeriod.month, 0, false),
    ).called(1);
    await teardownCard(tester);
  });

  testWidgets('selecting a day loads each ranking for that date once', (
    tester,
  ) async {
    await pumpTools(tester, const Size(1280, 850));
    final ranges = [
      for (var group = 0; group < 3; group++)
        (first: DateTime(2026, 12, 7), days: 1, group: group, onlyProxy: false),
    ];
    for (final range in ranges) {
      when(() => core.trafficRanks(range)).thenAnswer(
        (_) async => UsageRankPage(
          rows: [
            (name: 'day-${range.group}', traffic: const Traffic(down: 42)),
          ],
        ),
      );
    }
    await tester.tap(find.text('Traffic usage'));
    await tester.pumpAndSettle();
    final bar = find
        .descendant(of: find.byType(UsageBars), matching: find.byType(UsageBar))
        .last;
    await tester.tap(bar);
    await tester.pumpAndSettle();
    for (final range in ranges) {
      expect(find.text('day-${range.group}'), findsOneWidget);
      verify(() => core.trafficRanks(range)).called(1);
    }
    await tester.tap(bar);
    await tester.pumpAndSettle();
    expect(find.text('example.test'), findsOneWidget);
    expect(find.textContaining('day-'), findsNothing);
    await teardownCard(tester);
  });

  testWidgets('the desktop summary selects the usage destination', (
    tester,
  ) async {
    await pumpCard(tester, const WarpUsageCard(), size: const Size(1000, 800));
    await tester.tap(find.text('Traffic usage'));
    await tester.pumpAndSettle();
    expect(container.read(currentPageLabelProvider), PageLabel.usage);
    await teardownCard(tester);
  });

  testWidgets('live app ranking fills in when a process is identified', (
    tester,
  ) async {
    final apps = <UsageRank>[];
    when(() => core.getTrafficTimeline(any(), any(), any())).thenAnswer(
      (call) async => timeline(
        call.positionalArguments.first as UsagePeriod,
        ranks: [
          [...apps],
          const [(name: 'example.test', traffic: Traffic(down: 100))],
          const [],
        ],
      ),
    );
    container.read(initProvider.notifier).value = true;
    await pumpCard(tester, const WarpUsageCard(), size: const Size(430, 1100));
    await tester.tap(find.text('Traffic usage'));
    await tester.pumpAndSettle();
    expect(find.text('Apps'), findsOneWidget);
    expect(find.text('No app traffic identified yet'), findsOneWidget);
    expect(find.text('example.test'), findsOneWidget);

    apps.add((name: 'Reader', traffic: const Traffic(down: 100)));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('No app traffic identified yet'), findsNothing);
    expect(find.text('Reader'), findsOneWidget);
    expect(find.text('All apps'), findsNothing);
    await teardownCard(tester);
  });

  testWidgets(
    'usage drills down, changes dates, keeps session and cumulative totals',
    (tester) async {
      when(() => core.getTrafficTimeline(any(), any(), any())).thenAnswer(
        (c) async => timeline(
          c.positionalArguments[0] as UsagePeriod,
          offset: c.positionalArguments[1] as int,
        ),
      );
      container.read(initProvider.notifier).value = true;
      const session = Traffic(up: 128, down: 384);
      container.read(totalTrafficProvider.notifier).value = session;
      await pumpCard(tester, const WarpUsageCard());
      expect(find.text('This month  ${_traffic(6144)}'), findsOneWidget);
      await tester.tap(find.text('Traffic usage'));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(UsageView)), _size);
      expect(find.byType(WarpUsageCard), findsNothing);
      final details = find.byType(UsageDetails);
      expect(tester.widget<UsageDetails>(details).status, isNull);
      expect(find.text('75%'), findsOneWidget);
      final chart = find.descendant(
        of: details,
        matching: find.byType(UsageBars),
      );
      await tester.tapAt(tester.getTopRight(chart) + const Offset(-5, 65));
      await tester.pump();
      expect(find.textContaining('23:00'), findsOneWidget);
      await tester.tap(find.text('Week'));
      await tester.pumpAndSettle();
      expect(tester.widget<UsageBars>(chart).selected, isNull);
      await tester.tap(find.byTooltip('Previous period'));
      await tester.pumpAndSettle();
      verify(
        () => core.getTrafficTimeline(UsagePeriod.week, 1, false),
      ).called(1);
      await tester.tap(find.text('Month'));
      await tester.pumpAndSettle();
      expect(tester.widget<UsageBars>(chart).bars, hasLength(31));
      await tester.drag(chart, const Offset(0, -250));
      await tester.pumpAndSettle();
      expect(find.text(_traffic(session.speed)), findsOneWidget);
      expect(find.text(_traffic(9216)), findsOneWidget);
      container.read(totalTrafficProvider.notifier).value = const Traffic(
        up: 896,
        down: 1536,
      );
      await tester.pump();
      expect(find.text(_traffic(2432)), findsOneWidget);
      expect(tester.widget<UsageBars>(chart).range.period, UsagePeriod.month);
      await tester.scrollUntilVisible(
        find.text('example.test'),
        180,
        scrollable: find
            .descendant(of: details, matching: find.byType(Scrollable))
            .first,
      );
      expect(find.text('example.test'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await teardownCard(tester);
    },
  );

  testWidgets('ranking retention is opt-in and saving refreshes the page', (
    tester,
  ) async {
    var keep = 0;
    when(() => core.getTrafficTimeline(any(), any(), any())).thenAnswer(
      (c) async =>
          timeline(c.positionalArguments.first as UsagePeriod, keep: keep),
    );
    when(() => core.setRankHistory(7)).thenAnswer((_) async {
      keep = 7;
    });
    container.read(initProvider.notifier).value = true;
    await pumpCard(tester, const WarpUsageCard(), size: const Size(430, 1100));
    await tester.tap(find.text('Traffic usage'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ranking retention'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('7 days').last);
    await tester.pumpAndSettle();
    verifyNever(() => core.setRankHistory(any()));
    await tester.tap(find.byTooltip('Save').last);
    await tester.pumpAndSettle();
    verify(() => core.setRankHistory(7)).called(1);
    expect(
      tester.widget<UsageDetails>(find.byType(UsageDetails)).data!.keep,
      7,
    );
    expect(tester.takeException(), isNull);
    await teardownCard(tester);
  });

  testWidgets('ranking history opens a searchable list and per-domain detail', (
    tester,
  ) async {
    registerFallbackValue((
      first: DateTime(2026),
      days: 1,
      group: 0,
      onlyProxy: false,
    ));
    when(() => core.getTrafficTimeline(any(), any(), any())).thenAnswer(
      (c) async =>
          timeline(c.positionalArguments.first as UsagePeriod, keep: 7),
    );
    when(
      () => core.trafficRanks(
        any(),
        name: any(named: 'name'),
        page: any(named: 'page'),
        search: any(named: 'search'),
      ),
    ).thenAnswer(
      (_) async => const UsageRankPage(
        rows: [(name: 'reader.test', traffic: Traffic(down: 7168))],
        sum: UsageSlice(Traffic(down: 7168), Traffic(down: 3584)),
      ),
    );
    container.read(initProvider.notifier).value = true;
    await pumpCard(tester, const WarpUsageCard(), size: const Size(430, 1100));
    await tester.tap(find.text('Traffic usage'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(container.read(appSettingProvider).usagePeriod, 'week');
    await tester.scrollUntilVisible(
      find.text('All domains'),
      160,
      scrollable: find
          .descendant(
            of: find.byType(UsageDetails),
            matching: find.byType(Scrollable),
          )
          .first,
      maxScrolls: 8,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('All domains'));
    await tester.pumpAndSettle();
    expect(find.text('reader.test'), findsWidgets);
    await tester.tap(find.text('reader.test').last);
    await tester.pumpAndSettle();
    expect(find.text('50%'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await teardownCard(tester);
  });

  testWidgets('narrow usage distinguishes pending, zero and refresh failure', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final response = Completer<TrafficTimeline>();
    when(
      () => core.getTrafficTimeline(any(), any(), any()),
    ).thenAnswer((_) => response.future);
    container.read(initProvider.notifier).value = true;
    await pumpCard(tester, const WarpUsageCard(), size: const Size(320, 600));
    expect(find.text('—', findRichText: true), findsWidgets);
    expect(find.textContaining(_traffic(0)), findsNothing);
    response.complete(timeline(UsagePeriod.recent, bytes: 0));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining(_traffic(0)), findsWidgets);
    when(
      () => core.getTrafficTimeline(UsagePeriod.day, 0, false),
    ).thenThrow(const FormatException());
    await tester.tap(find.text('Traffic usage'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Retry'), findsOneWidget);
    when(
      () => core.getTrafficTimeline(UsagePeriod.day, 0, false),
    ).thenAnswer((_) async => timeline(UsagePeriod.day, bytes: 0));
    await tester.tap(find.textContaining('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('No traffic in this period'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await teardownCard(tester);
  });

  testWidgets('a late day response cannot replace a newer month', (
    tester,
  ) async {
    final lateDay = Completer<TrafficTimeline>();
    when(() => core.getTrafficTimeline(any(), any(), any())).thenAnswer(
      (c) async => timeline(c.positionalArguments.first as UsagePeriod),
    );
    when(
      () => core.getTrafficTimeline(UsagePeriod.day, 0, false),
    ).thenAnswer((_) => lateDay.future);
    container.read(initProvider.notifier).value = true;
    await pumpCard(tester, const WarpUsageCard());
    await tester.tap(find.text('Traffic usage'));
    await tester.pump();
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    lateDay.complete(timeline(UsagePeriod.day, bytes: 0));
    await tester.pump();
    expect(find.text('75%'), findsOneWidget);
    expect(find.text('No traffic in this period'), findsNothing);
    await teardownCard(tester);
  });

  testWidgets('proxy-only mode discards a pending full traffic response', (
    tester,
  ) async {
    final all = Completer<TrafficTimeline>();
    when(
      () => core.getTrafficTimeline(UsagePeriod.recent, 0, false),
    ).thenAnswer((_) => all.future);
    when(() => core.getTrafficTimeline(any(), 0, true)).thenAnswer(
      (c) async => timeline(c.positionalArguments.first as UsagePeriod),
    );
    container.read(initProvider.notifier).value = true;
    await pumpCard(tester, const WarpUsageCard());
    container
        .read(appSettingProvider.notifier)
        .update((v) => v.copyWith(onlyStatisticsProxy: true));
    await tester.pumpAndSettle();
    all.complete(timeline(UsagePeriod.recent, bytes: 0));
    await tester.pumpAndSettle();
    expect(find.text('This month  ${_traffic(6144)}'), findsOneWidget);
    await tester.tap(find.text('Traffic usage'));
    await tester.pumpAndSettle();
    expect(find.text('Direct'), findsNothing);
    verify(() => core.getTrafficTimeline(UsagePeriod.day, 0, true)).called(1);
    await teardownCard(tester);
  });

  testWidgets('reads each direction\'s speed and session total', (
    tester,
  ) async {
    addTraffic(const Traffic(up: 2048, down: 4096));
    addTraffic(const Traffic(up: 1024, down: 3072));
    container.read(totalTrafficProvider.notifier).value = const Traffic(
      up: 5120,
      down: 6144,
    );

    await pumpCard(tester, const NetworkSpeedCard());

    final upload = tileOf('Upload');
    final download = tileOf('Download');
    Finder inTile(Finder tile, String text) =>
        find.descendant(of: tile, matching: find.textContaining(text));
    expect(inTile(upload, '${_traffic(1024)}/s'), findsOneWidget);
    expect(inTile(upload, 'Total ${_traffic(5120)}'), findsOneWidget);
    expect(inTile(download, '${_traffic(3072)}/s'), findsOneWidget);
    expect(inTile(download, 'Total ${_traffic(6144)}'), findsOneWidget);
    expect(find.textContaining(_traffic(4096)), findsNothing);

    await teardownCard(tester);
  });

  testWidgets('a phone tile keeps its ratio and charts under its title', (
    tester,
  ) async {
    await pumpCard(tester, const NetworkSpeedCard());

    for (final label in ['Upload', 'Download']) {
      final tile = tileOf(label);
      final rect = tester.getRect(tile);
      expect(rect.height, closeTo(rect.width / 1.45, 0.5));

      final chart = tester.getRect(
        find.descendant(of: tile, matching: find.byType(LineChart)),
      );
      final title = tester.getRect(
        find.descendant(of: tile, matching: find.text(label)),
      );
      expect(chart.top, greaterThanOrEqualTo(title.bottom));
      expect(chart.bottom, greaterThanOrEqualTo(rect.bottom));
    }

    await teardownCard(tester);
  });

  testWidgets('a phone tile grows rather than clip a scaled up total', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pumpCard(tester, const NetworkSpeedCard());

    final rect = tester.getRect(tileOf('Upload'));
    expect(rect.height, greaterThan(rect.width / 1.45 + 1));
    final total = tester.getRect(find.textContaining('Total').first);
    expect(total.bottom, lessThanOrEqualTo(rect.bottom));
    expect(tester.takeException(), isNull);

    await teardownCard(tester);
  });

  testWidgets('a desktop card keeps its peak to the window it charts', (
    tester,
  ) async {
    addTraffic(const Traffic(up: 1 << 20));
    for (var i = 0; i < trafficSampleLength; i++) {
      addTraffic(const Traffic(up: 2048));
    }

    await pumpCard(tester, const SpeedCard(direction: TrafficDirection.upload));

    expect(find.textContaining(_traffic(1 << 20)), findsNothing);
    expect(find.textContaining('${_traffic(2048)}/s'), findsWidgets);

    await teardownCard(tester);
  });
}

String _traffic(num bytes) {
  final show = bytes.traffic;
  return '${show.value} ${show.unit}';
}
