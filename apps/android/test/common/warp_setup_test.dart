import 'dart:io';

import 'package:fl_clash/common/path.dart';
import 'package:fl_clash/common/preferences.dart';
import 'package:fl_clash/common/warp_setup.dart';
import 'package:fl_clash/common/warp_routing.dart';
import 'package:fl_clash/core/controller.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/app_paths.dart';
import '../helpers/test_profiles.dart';
import 'freev6_test.dart' show RecordingCore;

class _Core extends RecordingCore {
  bool reject = false;
  Future<void> Function()? whileValidating;
  @override
  Future<String?> validateConfig(String path) async {
    expect(await File(path).readAsString(), contains('proxies:'));
    await whileValidating?.call();
    return reject ? 'invalid profile' : null;
  }
}

class _Profiles extends TestProfiles {
  @override
  Future<void> putAndWait(Profile profile) async => put(profile);
}

class _Setup extends SetupAction {
  bool applied = false;
  @override
  void build() {}
  @override
  Future<bool> applyProfile({
    bool silence = false,
    bool force = false,
    Future<void> Function()? preloadInvoke,
  }) async => applied;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('recognizes managed and chained WARP profiles by ID', () async {
    SharedPreferences.setMockInitialValues({'flux6.warp.profile': 7});
    final profiles = [
      const Profile(id: 7, autoUpdateDuration: Duration.zero),
      const Profile(
        id: 8,
        autoUpdateDuration: Duration.zero,
        overrides: ProfileOverrides(warpProfileId: 7),
      ),
      const Profile(id: 9, autoUpdateDuration: Duration.zero),
    ];
    final container = ProviderContainer(
      overrides: [profilesProvider.overrideWithValue(profiles)],
    );
    addTearDown(container.dispose);
    container.listen(usesWarpProvider, (_, _) {});
    for (final id in [7, 8, 9]) {
      container.read(currentProfileIdProvider.notifier).value = id;
      expect(await container.read(usesWarpProvider.future), id != 9);
    }
  });

  test(
    'first launch retries the same profile and skips completed setup on relaunch',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'flux6-first-start',
      );
      addTearDown(() => directory.delete(recursive: true));
      await useAppPaths(directory);
      SharedPreferences.setMockInitialValues({});
      await preferences.rebind();
      final core = _Core();
      final setup = _Setup();
      final container = ProviderContainer(
        overrides: [
          coreHandlerProvider.overrideWithValue(CoreController.scoped(core)),
          profilesProvider.overrideWith(_Profiles.new),
          setupActionProvider.overrideWith(() => setup),
        ],
      );
      addTearDown(container.dispose);
      container.listen(currentProfileIdProvider, (_, _) {});
      String? stored;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const channel = MethodChannel('dev.freev6.mobile/storage');
      messenger.setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'read':
            return stored;
          case 'write':
            stored = call.arguments as String;
            return null;
          case 'protect':
            return call.arguments;
          case 'unprotect':
            return call.arguments;
          default:
            throw StateError(call.method);
        }
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final action = container.read(warpSetupProvider.notifier);
      await action.prepare(automatic: true);
      expect(container.read(warpSetupProvider), WarpSetupStatus.profileFailed);
      final id = container.read(profilesProvider).single.id;
      setup.applied = true;
      await action.prepare(automatic: true);
      expect(container.read(warpSetupProvider), WarpSetupStatus.ready);
      expect(container.read(profilesProvider).single.id, id);
      expect((await preferences.getConfig())?.currentProfileId, id);
      await action.prepare(automatic: true);
      expect(core.registrations, 1);
      expect(core.profiles.length, 2);
      final original = await action.readRouting();
      expect(original.policy.campus, const WarpRouting().campus);
      const custom = WarpRouting(
        campus: [],
        mode: WarpBlockMode.custom,
        domains: ['ads.example'],
      );
      expect(await action.prepare(routing: custom), WarpSaveResult.applied);
      expect((await action.readRouting()).policy.sameAs(custom), isTrue);
      expect(
        await action.prepare(
          routing: const WarpRouting(),
          expected: original.policy,
        ),
        WarpSaveResult.conflict,
      );
      core.reject = true;
      expect(
        await action.prepare(routing: const WarpRouting()),
        WarpSaveResult.failed,
      );
      expect((await action.readRouting()).policy.sameAs(custom), isTrue);
      core.reject = false;
      final source = File(await appPath.getProfilePath(id.toString()));
      core.whileValidating = () async {
        await source.writeAsString(
          '\n# concurrent edit\n',
          mode: FileMode.append,
        );
      };
      expect(
        await action.prepare(routing: const WarpRouting()),
        WarpSaveResult.conflict,
      );
      expect(await source.readAsString(), contains('# concurrent edit'));
      core.whileValidating = null;
      final other = Profile.normal(label: 'Subscription');
      container.read(profilesProvider.notifier).put(other);
      container.read(currentProfileIdProvider.notifier).value = other.id;
      expect(
        await action.prepare(
          routing: const WarpRouting(campus: [], mode: WarpBlockMode.off),
        ),
        WarpSaveResult.saved,
      );
      expect(container.read(currentProfileIdProvider), other.id);
      expect(core.profiles.length, 2);
      await action.prepare();
      expect((await action.readRouting()).policy.mode, WarpBlockMode.off);
      expect(core.registrations, 1);
    },
  );
}
