import 'package:fl_clash/common/warp_exit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const hop = '♻️ 自动选择';
  const warp = {
    'proxies': [
      {'name': 'hop', 'type': 'masque'},
    ],
    'proxy-groups': [
      {
        'name': hop,
        'type': 'url-test',
        'proxies': ['hop'],
      },
      {
        'name': warpExitSelector,
        'type': 'select',
        'proxies': [hop],
      },
    ],
    'rules': ['DOMAIN-SUFFIX,campus.test,DIRECT', 'MATCH,$warpExitSelector'],
  };
  test('both modes use personal exits while the dialer only sees WARP', () {
    final config = composeWarpExit(warp, {
      'proxies': [
        {'name': 'hop', 'type': 'vless', 'dialer-proxy': 'DIRECT'},
        {'name': 'local', 'type': 'direct'},
      ],
      'rules': ['MATCH,DIRECT'],
    });
    final groups = {for (final g in config['proxy-groups']) g['name']: g};
    expect(groups[hop]['proxies'], ['hop']);
    for (final name in [warpExitSelector, 'GLOBAL']) {
      expect(groups[name]['proxies'], ['hop-01']);
      expect(groups[name]['empty-fallback'], 'REJECT');
    }
    expect(config['proxies'].last['dialer-proxy'], warpEntrySelector);
    expect(groups[warpEntrySelector]['proxies'], [hop, 'hop']);
    expect(config['rules'], warp['rules']);
  });

  test(
    'nested subscription groups keep their names, members and strategy in both exit modes',
    () {
      final config = composeWarpExit(warp, {
        'proxies': [
          {'name': 'hop', 'type': 'socks5'},
          {'name': 'Tokyo', 'type': 'http'},
        ],
        'proxy-groups': [
          {
            'name': 'policy only',
            'type': 'select',
            'proxies': ['DIRECT', 'REJECT'],
          },
          {
            'name': 'Main',
            'type': 'select',
            'proxies': ['Region', 'policy only'],
          },
          {
            'name': 'Region',
            'type': 'url-test',
            'proxies': ['Tokyo', 'hop'],
            'tolerance': 50,
          },
        ],
        'rules': ['MATCH,Main'],
      });
      final groups = {for (final g in config['proxy-groups']) g['name']: g};
      expect(groups['Main']['proxies'], ['Region']);
      expect(groups['Region']['proxies'], ['Tokyo', 'hop-01']);
      expect(groups['Region']['type'], 'url-test');
      expect(groups['Region']['tolerance'], 50);
      expect(groups, isNot(contains('policy only')));
      for (final root in [warpExitSelector, 'GLOBAL']) {
        expect(groups[root]['proxies'], ['Main', 'hop-01', 'Tokyo']);
      }
      expect(groups[warpEntrySelector]['proxies'], [warpAutomaticGroup, 'hop']);
    },
  );

  test(
    'include-all groups keep the original filter and cannot include the WARP underlay',
    () {
      final config = composeWarpExit(warp, {
        'proxies': [
          {'name': 'HK-1', 'type': 'http'},
        ],
        'proxy-providers': {
          'HK': {
            'type': 'inline',
            'payload': [
              {'name': 'HK-2', 'type': 'socks5'},
            ],
          },
        },
        'proxy-groups': [
          {
            'name': 'HK',
            'type': 'select',
            'include-all': true,
            'filter': '^HK-',
          },
        ],
      });
      final groups = {for (final g in config['proxy-groups']) g['name']: g};
      final group = groups['HK'];
      expect(group['include-all-proxies'], true);
      expect(group, isNot(contains('include-all')));
      expect(group['use'], ['HK-01']);
      expect(group['filter'], '^HK-');
      final blocked = RegExp(group['exclude-filter'] as String);
      expect(blocked.hasMatch('hop'), true);
      expect(blocked.hasMatch('HK-1'), false);
      final overrides = config['proxy-providers']['HK-01']['override'];
      expect(overrides, isNot(contains('additional-prefix')));
      expect(overrides['dialer-proxy'], warpEntrySelector);
    },
  );

  test('mixed exits keep usable nodes and prune incompatible groups', () {
    final config = composeWarpExit(warp, {
      'proxies': [
        {'name': 'usable', 'type': 'trojan'},
        {'name': 'udp', 'type': 'tuic'},
      ],
      'proxy-groups': [
        {
          'name': 'bad',
          'type': 'select',
          'proxies': ['udp'],
        },
        {
          'name': 'mixed',
          'type': 'select',
          'proxies': ['usable', 'udp'],
        },
      ],
      'proxy-providers': {
        'inline': {
          'type': 'inline',
          'payload': [
            {'name': 'ok', 'type': 'ss'},
            {'name': 'bad', 'type': 'wireguard'},
          ],
        },
      },
    });
    final groups = {for (final g in config['proxy-groups']) g['name']: g};
    expect(groups, isNot(contains('bad')));
    expect(groups['mixed']['proxies'], ['usable']);
    expect(config['proxies'], hasLength(2));
    expect(config['proxy-providers']['inline']['payload'], [
      {'name': 'ok', 'type': 'ss'},
    ]);
  });

  test('an incompatible subscription cannot fall back to WARP alone', () {
    for (final type in [
      'hysteria',
      'hysteria2',
      'tuic',
      'wireguard',
      'masque',
      'unknown',
    ]) {
      final nodes = [
        {'type': type, 'name': 'exit'},
      ];
      expect(
        () => composeWarpExit(warp, {
          'proxies': nodes,
          'proxy-providers': {
            'only': {'type': 'inline', 'payload': nodes},
          },
        }),
        throwsFormatException,
      );
    }
  });

  test('provider refresh applies the same first hop to new nodes', () {
    final config = composeWarpExit(warp, {
      'proxy-providers': {
        'sub': {
          'type': 'http',
          'url': 'https://example.org/proxies',
          'exclude-type': 'vmess',
          'override': {
            'dialer-proxy': 'DIRECT',
            'override-expr': ['untrusted'],
          },
        },
      },
    });
    final provider = config['proxy-providers']['sub'];
    expect(provider['override']['dialer-proxy'], warpEntrySelector);
    expect(provider['proxy'], warpEntrySelector);
    expect(provider['override'], isNot(contains('override-expr')));
    expect(
      provider['exclude-type'].split('|'),
      containsAll(['direct', 'wireguard', 'tuic', 'hysteria2', 'vmess']),
    );
    for (final group in (config['proxy-groups'] as List).where(
      (g) => [warpExitSelector, 'GLOBAL'].contains(g['name']),
    )) {
      expect(group['use'], ['sub']);
      expect(group['empty-fallback'], 'REJECT');
    }
  });

  test(
    'an empty link or a missing WARP first hop cannot become a direct exit',
    () {
      expect(
        () => composeWarpExit(warp, {
          'proxies': [
            {'type': 'direct'},
          ],
        }),
        throwsFormatException,
      );
      expect(
        () => composeWarpExit(
          {...warp, 'proxies': []},
          {
            'proxies': [
              {'name': 'exit', 'type': 'ss'},
            ],
          },
        ),
        throwsFormatException,
      );
    },
  );
}
