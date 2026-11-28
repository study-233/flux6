import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/warp_routing.dart';
import 'package:fl_clash/common/warp_setup.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/profiles/warp_routing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

class _Warp extends WarpSetup {
  @override
  Future<({WarpRouting policy, List<String> builtins})> readRouting() async =>
      (policy: const WarpRouting(), builtins: ['blocked.example']);

  @override
  Future<WarpSaveResult> prepare({
    bool automatic = false,
    WarpRouting? routing,
    WarpRouting? expected,
  }) async => WarpSaveResult.saved;
}

void main() {
  for (final size in [const Size(375, 750), const Size(1100, 800)]) {
    testWidgets('routing controls and mode feedback fit ${size.width}', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final container = ProviderContainer(
        overrides: [warpSetupProvider.overrideWith(_Warp.new)],
      );
      globalState.container = container;
      addTearDown(container.dispose);
      container.read(viewSizeProvider.notifier).value = size;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const TestApp(child: WarpRoutingPage()),
        ),
      );
      await tester.pumpAndSettle();
      final l = currentAppLocalizations;
      expect(find.text(l.warpCampus), findsOneWidget);
      expect(find.text(l.warpIpv6Check), findsOneWidget);
      for (final mode in [Mode.global, Mode.direct]) {
        container
            .read(patchClashConfigProvider.notifier)
            .update((config) => config.copyWith(mode: mode));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('${l.outboundMode} · ${mode.label}'),
          findsOneWidget,
        );
      }
      await tester.tap(find.byTooltip(l.save));
      await tester.pumpAndSettle();
      expect(find.text(l.warpSaved), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
