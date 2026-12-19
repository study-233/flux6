import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/warp_setup.dart';
import 'package:fl_clash/core/controller.dart';
import 'package:fl_clash/core/interface.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/action.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/providers/core.dart';
import 'package:fl_clash/providers/database.dart';
import 'package:fl_clash/state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:yaml/yaml.dart';

import '../helpers/app_paths.dart';
import '../helpers/test_app.dart';
import '../helpers/test_profiles.dart';

class _MockCoreHandlerInterface extends Mock implements CoreHandlerInterface {}

class _StoredProfiles extends TestProfiles {
  @override
  Future<void> putAndWait(Profile profile) async => put(profile);
}

class _ReadyWarp extends WarpSetup {
  @override
  Future<int> ensureWarpProfile() async => 42;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory home;
  late _MockCoreHandlerInterface core;
  late ProviderContainer container;

  setUpAll(() async {
    loadAppLocalizations(const Locale('en'));
    globalState.packageInfo = PackageInfo(
      appName: 'Flux6',
      packageName: 'test.flux6',
      version: '0',
      buildNumber: '0',
    );
    home = Directory.systemTemp.createTempSync('flclash-profiles-action-');
    await useAppPaths(home);
  });

  tearDownAll(() {
    if (home.existsSync()) home.deleteSync(recursive: true);
  });

  setUp(() {
    core = _MockCoreHandlerInterface();
    when(() => core.validateConfig(any())).thenAnswer((_) async => null);
    container = ProviderContainer(
      overrides: [
        profilesProvider.overrideWith(_StoredProfiles.new),
        warpSetupProvider.overrideWith(_ReadyWarp.new),
        coreHandlerProvider.overrideWithValue(CoreController.scoped(core)),
      ],
    );
    addTearDown(container.dispose);
    globalState.container = container;
  });

  void decodesTo(String link, List<Map<String, dynamic>> proxies) {
    when(
      () => core.decodeShareLinks([link]),
    ).thenAnswer((_) async => [proxies]);
  }

  Future<void> pumpHost(WidgetTester tester) async {
    const size = Size(1200, 1000);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    container.read(viewSizeProvider.notifier).value = size;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TestApp(child: SizedBox()),
      ),
    );
  }

  Future<List<Map>> savedProxies(Profile profile) async {
    final config = loadYaml(await (await profile.file).readAsString()) as Map;
    return [for (final proxy in config['proxies'] as List) proxy as Map];
  }

  for (final edit in [
    'save',
    'delete',
    'change address',
    'reject after delete',
  ]) {
    test('an outdated download is discarded on $edit', () async {
      final previous = HttpOverrides.current;
      HttpOverrides.global = null;
      addTearDown(() => HttpOverrides.global = previous);
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((req) {
        req.response.write('stale');
        req.response.close();
      });
      final action = container.read(profilesActionProvider.notifier);
      final profile = Profile.normal(
        url: 'http://127.0.0.1:${server.port}/config',
      );
      action.putProfile(profile);
      final target = await profile.file;
      await target.writeAsString('original');
      final validating = Completer<void>();
      final finish = Completer<String?>();
      when(() => core.convertProxies(any())).thenAnswer((_) async => []);
      when(() => core.validateConfig(any())).thenAnswer((call) async {
        if (await File(
              call.positionalArguments.first as String,
            ).readAsString() ==
            'stale') {
          validating.complete();
          return finish.future;
        }
        return null;
      });
      final downloading = action.updateProfile(profile, showLoading: true);
      await validating.future;
      switch (edit) {
        case 'save':
          await action.saveContent(profile, utf8.encode('manual'));
        case 'delete':
        case 'reject after delete':
          await container.read(profilesProvider.notifier).del(profile.id);
          await target.delete();
        case 'change address':
          action.putProfile(
            profile.copyWith(url: 'https://new.example/config'),
          );
      }
      finish.complete(edit == 'reject after delete' ? 'outdated' : null);
      await downloading;
      expect(container.read(updatingKeysProvider), isEmpty);
      if (edit == 'delete' || edit == 'reject after delete') {
        expect(await target.exists(), isFalse);
        expect(container.read(profilesProvider), isEmpty);
      } else {
        expect(
          await target.readAsString(),
          edit == 'save' ? 'manual' : 'original',
        );
        if (edit == 'change address') {
          expect(
            container.read(profilesProvider).single.url,
            'https://new.example/config',
          );
        }
      }
    });
  }

  group('WARP exit imports', () {
    setUp(() {
      when(() => core.readConfig(any())).thenAnswer(
        (call) async => Map<String, dynamic>.from(
          loadPlainYaml(
                await File(
                  call.positionalArguments.first as String,
                ).readAsString(),
              )
              as Map,
        ),
      );
      when(() => core.validateProxies(any())).thenAnswer((_) async => {});
    });
    test('a single share link is saved, selected and bound to WARP', () async {
      const link = 'trojan://test@node.example:443#Tokyo';
      decodesTo(link, [
        {'type': 'trojan', 'name': 'Tokyo', 'server': 'node.example'},
      ]);
      await container.read(profilesActionProvider.notifier).addWarpExit(link);
      final profile = container.read(profilesProvider).single;
      expect(profile.type, ProfileType.file);
      expect(profile.realLabel, 'Tokyo');
      expect(
        Profile.fromJson(
          jsonDecode(jsonEncode(profile)),
        ).overrides.warpProfileId,
        42,
      );
      expect(container.read(currentProfileIdProvider), profile.id);
    });

    test(
      'a subscription keeps its URL and a rejected refresh keeps the last working nodes',
      () async {
        final previous = HttpOverrides.current;
        HttpOverrides.global = null;
        addTearDown(() => HttpOverrides.global = previous);
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        var body =
            'proxies: [{name: Tokyo, type: socks5, server: proxy.test, port: 1080}]';
        server.listen((req) {
          req.response.write(body);
          req.response.close();
        });
        final url = 'http://127.0.0.1:${server.port}/sub';
        final action = container.read(profilesActionProvider.notifier);
        await action.addWarpExit(url);
        final profile = container.read(profilesProvider).single;
        expect(profile.type, ProfileType.url);
        expect(profile.url, url);
        expect(profile.overrides.warpProfileId, 42);
        expect(container.read(currentProfileIdProvider), profile.id);
        body = 'proxies: [{name: unsupported, type: hysteria2}]';
        await expectLater(
          action.updateProfile(profile),
          throwsA(isA<MessageException>()),
        );
        expect((await savedProxies(profile)).single['name'], 'Tokyo');
        body = 'proxies: [{name: local, type: direct}]';
        await expectLater(
          action.updateProfile(profile),
          throwsA(isA<MessageException>()),
        );
        expect((await savedProxies(profile)).single['name'], 'Tokyo');
      },
    );
  });

  group('addProfileFromLink with a share link', () {
    test('saves a file profile named after the proxy it holds', () async {
      const link = 'vless://id@hk.example.com:443#HK';
      decodesTo(link, [
        {'name': 'HK', 'type': 'vless', 'server': 'hk.example.com'},
      ]);

      await container
          .read(profilesActionProvider.notifier)
          .addProfileFromLink(link);

      final profile = container.read(profilesProvider).single;
      expect(profile.type, ProfileType.file);
      expect(profile.url, isEmpty);
      expect(profile.label, 'HK');
      expect(await savedProxies(profile), [
        {'name': 'HK', 'type': 'vless', 'server': 'hk.example.com'},
      ]);
      verify(() => core.validateConfig(any())).called(1);
    });

    test(
      'a normal import keeps a protocol excluded from WARP chains',
      () async {
        const link = 'hysteria2://test@node.example:443#Tokyo';
        decodesTo(link, [
          {'type': 'hysteria2', 'name': 'Tokyo', 'server': 'node.example'},
        ]);
        await container
            .read(profilesActionProvider.notifier)
            .addProfileFromLink(link);
        final profile = container.read(profilesProvider).single;
        expect(profile.overrides.warpProfileId, isNull);
        expect((await savedProxies(profile)).single['type'], 'hysteria2');
      },
    );

    test('names an unnamed proxy after its server', () async {
      const link = 'ss://YWVzLTEyOC1nY206cGFzcw@ss.example.com:8388';
      decodesTo(link, [
        {'name': '', 'type': 'ss', 'server': 'ss.example.com'},
      ]);

      await container
          .read(profilesActionProvider.notifier)
          .addProfileFromLink(link, label: 'Mine');

      final profile = container.read(profilesProvider).single;
      expect(profile.label, 'Mine');
      expect((await savedProxies(profile)).single['name'], 'ss.example.com');
    });

    test('moves a proxy off a name mihomo reserves', () async {
      const link = 'trojan://pass@t.example.com:443#DIRECT';
      decodesTo(link, [
        {'name': 'DIRECT', 'type': 'trojan', 'server': 't.example.com'},
      ]);

      await container
          .read(profilesActionProvider.notifier)
          .addProfileFromLink(link);

      final profile = container.read(profilesProvider).single;
      expect((await savedProxies(profile)).single['name'], 'DIRECT-01');
    });

    testWidgets('reports a link no proxy can be read from and adds nothing', (
      tester,
    ) async {
      const link = 'vmess://not-base64';
      decodesTo(link, const []);
      await pumpHost(tester);

      await container
          .read(profilesActionProvider.notifier)
          .addProfileFromLink(link);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(find.text(currentAppLocalizations.shareLinksInvalid), findsOne);
      expect(container.read(profilesProvider), isEmpty);
      verifyNever(() => core.validateConfig(any()));
    });
  });

  group('addProfilesFromLinks with share links', () {
    const links = [
      'vless://id@hk.example.com:443#HK',
      'trojan://pass@hk2.example.com:443#HK',
      'ss://YWVzLTEyOC1nY206cGFzcw@ss.example.com:8388',
    ];

    test('makes one profile of all their proxies', () async {
      when(() => core.decodeShareLinks(links)).thenAnswer(
        (_) async => [
          [
            {'name': 'HK', 'type': 'vless', 'server': 'hk.example.com'},
          ],
          [
            {'name': 'HK', 'type': 'trojan', 'server': 'hk2.example.com'},
          ],
          [
            {'name': '', 'type': 'ss', 'server': 'ss.example.com'},
          ],
        ],
      );

      await container
          .read(profilesActionProvider.notifier)
          .addProfilesFromLinks(links);

      final profile = container.read(profilesProvider).single;
      expect(profile.type, ProfileType.file);
      expect(
        profile.label,
        currentAppLocalizations.proxiesProfileLabel('HK', 3),
      );
      expect(
        [for (final proxy in await savedProxies(profile)) proxy['name']],
        ['HK', 'HK-01', 'ss.example.com'],
      );
      verify(() => core.decodeShareLinks(links)).called(1);
    });

    testWidgets('names the link no proxy can be read from and adds nothing', (
      tester,
    ) async {
      when(() => core.decodeShareLinks(links)).thenAnswer(
        (_) async => [
          [
            {'name': 'HK', 'type': 'vless', 'server': 'hk.example.com'},
          ],
          const [],
          [
            {'name': '', 'type': 'ss', 'server': 'ss.example.com'},
          ],
        ],
      );
      await pumpHost(tester);

      await container
          .read(profilesActionProvider.notifier)
          .addProfilesFromLinks(links);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      final l10n = currentAppLocalizations;
      expect(
        find.text(
          l10n.failedItem(links.first, l10n.shareLinkUnreadable(links[1])),
        ),
        findsOne,
      );
      expect(container.read(profilesProvider), isEmpty);
      verifyNever(() => core.validateConfig(any()));
    });
  });
}
