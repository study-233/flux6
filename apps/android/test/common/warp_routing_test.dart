import 'package:fl_clash/common/warp_routing.dart';
import 'package:fl_clash/common/warp_ipv6.dart';
import 'package:fl_clash/core/method.dart';
import 'package:fl_clash/core/spill.dart';
import 'package:flutter_test/flutter_test.dart';

import 'freev6_test.dart';

class _LegacyCore extends RecordingCore {
  @override
  Future<Object?> invokeMethod({
    required CoreMethod method,
    Object? arguments,
    Duration? timeout,
    CoreResultModel? model,
  }) async => [
    'https://example.test/Nodes.list',
    'https://example.test/BanAD.list',
  ];
}

void main() {
  test('new and legacy profiles get defaults; saved campus lists are kept', () {
    expect(WarpRouting.fromProfile(null).campus, [
      'edu.cn',
      '202.204.48.66/32',
    ]);
    const previous = WarpRouting(campus: ['edu.cn']);
    expect(
      WarpRouting.fromProfile({WarpRouting.key: previous.toJson()}).campus,
      previous.campus,
    );
    expect(WarpRouting.fromProfile({}).campus, const WarpRouting().campus);
    const policy = WarpRouting(campus: [], mode: WarpBlockMode.off);
    final edited = withWarpRouting(
      {
        'rules': [
          'DOMAIN-SUFFIX,blocked.example,REJECT',
          'DOMAIN,keep.example,DIRECT',
          'MATCH,WARP',
        ],
        'rule-providers': {'mine': {}},
      },
      policy,
      ['DOMAIN-SUFFIX,blocked.example,REJECT'],
      [],
    );
    expect(WarpRouting.fromProfile(edited).sameAs(policy), isTrue);
    expect(edited['rules'], ['DOMAIN,keep.example,DIRECT', 'MATCH,WARP']);
    expect(edited['rule-providers'], {'mine': {}});
  });

  test(
    'editing a legacy profile preserves hand-written direct rules',
    () async {
      const manual = 'DOMAIN-SUFFIX,edu.cn,DIRECT';
      final legacy = {
        'rules': [manual, 'MATCH,WARP'],
      };
      final initial = WarpRouting.fromProfile(legacy);
      final core = RecordingCore();
      const cleared = WarpRouting(campus: [], mode: WarpBlockMode.off);
      final saved = withWarpRouting(
        legacy,
        cleared,
        await initial.renderedPolicy(legacy).rules(core),
        await cleared.rules(core),
      );
      expect(saved['rules'], [manual, 'MATCH,WARP']);
      expect(WarpRouting.fromProfile(saved).campus, isEmpty);
    },
  );

  test(
    'turning off a built-in list after an upgrade removes its original entries',
    () {
      const policy = WarpRouting(campus: []);
      final source = withWarpRouting(
        {
          'rules': ['MATCH,WARP'],
        },
        policy,
        [],
        ['DOMAIN-SUFFIX,old.example,REJECT'],
      );
      final original = WarpRouting.fromProfile(source).renderedPolicy(source);
      expect(original.mode, WarpBlockMode.custom);
      expect(original.domains, ['old.example']);
    },
  );
  test(
    'only untouched legacy routing tables lose redundant providers',
    () async {
      final core = _LegacyCore();
      Map<String, Object?> legacy() => {
        'rule-providers': {
          for (final (name, file) in [('rule00', 'Nodes'), ('rule01', 'BanAD')])
            name: {
              'type': 'http',
              'behavior': 'classical',
              'format': 'text',
              'interval': 86400,
              'url': 'https://example.test/$file.list',
              'path': './ruleset/$name.list',
            },
        },
        'rules': [
          'RULE-SET,rule00,🚀 节点选择',
          'RULE-SET,rule01,🛑 全球拦截',
          'GEOIP,LAN,DIRECT,no-resolve',
          'MATCH,🚀 节点选择',
        ],
      };
      final stock = legacy();
      await compactLegacyWarpRules(stock, [], core);
      expect((stock['rule-providers'] as Map).keys, ['rule01']);
      expect(stock['rules'], [
        'RULE-SET,rule01,🛑 全球拦截',
        'GEOIP,LAN,DIRECT,no-resolve',
        'MATCH,🚀 节点选择',
      ]);
      final custom = legacy()
        ..['dns'] = {
          'nameserver-policy': {'rule-set:rule00': 'system'},
        };
      await compactLegacyWarpRules(custom, [], core);
      expect((custom['rule-providers'] as Map).length, 2);
    },
  );

  test(
    'IPv6 diagnosis separates missing address, unreachable endpoints and inconclusive enumeration',
    () async {
      final targets = <String>[];
      Future<bool> miss(String target) async {
        targets.add(target);
        return false;
      }

      expect(
        await diagnoseWarpIpv6(hasAddress: () async => false, canConnect: miss),
        WarpIpv6Status.noAddress,
      );
      expect(targets.toSet(), hasLength(2));
      expect(
        await diagnoseWarpIpv6(hasAddress: () async => true, canConnect: miss),
        WarpIpv6Status.unreachable,
      );
      expect(
        await diagnoseWarpIpv6(
          hasAddress: () async => throw Exception(),
          canConnect: miss,
        ),
        WarpIpv6Status.unknown,
      );
      expect(
        await diagnoseWarpIpv6(
          hasAddress: () async => throw Exception(),
          canConnect: (_) async => true,
        ),
        WarpIpv6Status.reachable,
      );
    },
  );
}
