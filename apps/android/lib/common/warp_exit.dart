import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/warp_routing.dart';
import 'package:fl_clash/providers/state.dart';
import 'package:flutter/foundation.dart';

const warpEntrySelector = 'WARP 入口';
const warpAutomaticGroup = '♻️ 自动选择';
const warpExitSelector = '🚀 节点选择';
// WARP exits must be able to dial through the MASQUE entry. Keep this
// policy local to chained profiles, including future provider refreshes.
const _warpExitTypes = {
  'ss',
  'ssr',
  'socks5',
  'http',
  'vmess',
  'vless',
  'trojan',
  'anytls',
};
// The bundled mihomo provider accepts an exclusion list, not an allowlist.
const _excludedProviderTypes = {
  'direct',
  'dns',
  'reject',
  'pass',
  'rematch',
  'hysteria',
  'hysteria2',
  'tuic',
  'wireguard',
  'masque',
  'shadowquic',
  'snell',
  'gost-relay',
  'ssh',
  'mieru',
  'sudoku',
  'trusttunnel',
  'openvpn',
  'tailscale',
  'zerotier',
  'easytier',
};

bool isWarpExitNode(Object? node) =>
    node is Map && _warpExitTypes.contains(node['type']);

bool isWarpExitProvider(Object? provider) =>
    provider is Map &&
    (provider['type'] == 'http' && provider['url'] is String ||
        provider['type'] == 'inline' &&
            provider['payload'] is List &&
            (provider['payload'] as List).any(isWarpExitNode));

Future<Map<String, dynamic>> buildWarpExitConfig(
  int warpProfileId,
  Map<String, dynamic> subscription,
) async {
  final source = await readWarpSource(warpProfileId);
  if (source == null) {
    throw MessageException(currentAppLocalizations.warpSetupFailed);
  }
  return compute((input) => composeWarpExit(input.$1, input.$2), (
    source.document,
    subscription,
  ));
}

/// Only import outbounds. The managed WARP profile owns routing and DNS.
Map<String, dynamic> composeWarpExit(
  Map<String, dynamic> warp,
  Map<String, dynamic> subscription,
) {
  final warpNodes = (warp['proxies'] as List).cast<Map>();
  final groups = (warp['proxy-groups'] as List).cast<Map>();
  final underlay = groups
      .where((g) => g['name'] == warpAutomaticGroup)
      .firstOrNull;
  final endpoints = {
    for (final node in warpNodes)
      if (node['type'] == 'masque' && node['dialer-proxy'] == null)
        node['name'],
  };
  final hops = (underlay?['proxies'] as List? ?? [])
      .where(endpoints.contains)
      .toList();
  if (hops.isEmpty || !groups.any((g) => g['name'] == warpExitSelector)) {
    throw const FormatException('Missing WARP endpoints');
  }
  final names = {
    ...reservedCustomProxyNames,
    ...outboundNamesOf(warp),
    warpEntrySelector,
    ...?(warp['proxy-providers'] as Map?)?.keys.whereType<String>(),
  };
  final nodeNames = <String, String>{};
  final nodes = <Map<String, dynamic>>[];
  for (final raw in subscription['proxies'] as List? ?? const []) {
    if (raw is! Map || !isWarpExitNode(raw)) continue;
    final node = Map<String, dynamic>.from(raw);
    final original = linkProxyName(node);
    final name = freeProxyName(original, names);
    nodeNames[original] = name;
    nodes.add({...node, 'name': name, 'dialer-proxy': warpEntrySelector});
  }
  final rawProviders = Map<String, dynamic>.from(
    subscription['proxy-providers'] as Map? ?? {},
  )..removeWhere((_, value) => !isWarpExitProvider(value));
  final sourceGroups = _subscriptionGroups(
    subscription,
    nodeNames.keys.toSet(),
    rawProviders.keys.toSet(),
  );
  final groupNames = {
    for (final name in sourceGroups.keys) name: freeProxyName(name, names),
  };
  final members = {...nodeNames, ...groupNames};
  final providers = Map<String, dynamic>.from(
    warp['proxy-providers'] as Map? ?? {},
  );
  final providerNames = <String, String>{};

  for (final entry in rawProviders.entries) {
    final raw = entry.value as Map;
    final original = entry.key.toString();
    final name = freeProxyName(original, names);
    providerNames[original] = name;
    providers[name] = {
      ...raw,
      if (raw['payload'] case final List payload)
        'payload': payload.where(isWarpExitNode).toList(),
      'proxy': warpEntrySelector,
      'exclude-type': {
        ..._excludedProviderTypes,
        if (raw['exclude-type'] case final String types) ...types.split('|'),
      }.where((t) => t.isNotEmpty).join('|'),
      'override': _providerOverride(raw['override'] as Map?, name, names),
    };
  }
  if (nodes.isEmpty && providerNames.isEmpty) {
    throw const FormatException('No proxy nodes in link');
  }
  final importedGroups = <Map<String, dynamic>>[];
  final children = <String>{};
  for (final entry in sourceGroups.entries) {
    final g = entry.value;
    final refs = (g['proxies'] as List? ?? const []).whereType<String>();
    children.addAll(refs.where(groupNames.containsKey));
    final explicit = [
      for (final ref in refs)
        if (members[ref] case final String n) n,
    ];
    final use = <String>{
      for (final key in g['use'] as List? ?? const [])
        if (providerNames[key] case final String n) n,
      if (g['include-all'] == true || g['include-all-providers'] == true)
        ...providerNames.values,
    };
    final includeNodes =
        g['include-all'] == true || g['include-all-proxies'] == true;
    final imported = Map<String, dynamic>.from(g)
      ..remove('include-all')
      ..remove('include-all-providers')
      ..remove('include-all-proxies')
      ..remove('proxies')
      ..remove('use');
    importedGroups.add({
      ...imported,
      'name': groupNames[entry.key],
      'empty-fallback': 'REJECT',
      if (explicit.isNotEmpty)
        'proxies': explicit
      else if (!includeNodes && use.isEmpty)
        'proxies': ['REJECT'],
      if (use.isNotEmpty) 'use': use.toList(),
      if (includeNodes) ...{
        'include-all-proxies': true,
        // Mihomo expands include-all against the entire merged configuration.
        // Keep its regex engine and exclude names supplied by the managed WARP profile.
        'exclude-filter': [
          if (g['exclude-filter'] case final String filter
              when filter.isNotEmpty)
            filter,
          _exactNames(warpNodes.map((n) => n['name']).whereType<String>()),
        ].join('`'),
      },
    });
  }
  final defaultExit = lastMatchTarget(
    (subscription['rules'] as List? ?? const []).whereType<String>().toList(),
  );
  final roots = <String>{
    if (members[defaultExit] case final String name) name,
    for (final key in groupNames.keys)
      if (!children.contains(key)) groupNames[key]!,
  };
  Map<String, dynamic> selector(String name) => {
    'name': name,
    'type': 'select',
    'empty-fallback': 'REJECT',
    if (roots.isNotEmpty || nodes.isNotEmpty)
      'proxies': {...roots, ...nodeNames.values}.toList(),
    if (providerNames.isNotEmpty) 'use': providerNames.values.toList(),
  };
  return {
    ...warp,
    'proxies': [...warpNodes, ...nodes],
    'proxy-providers': providers,
    'proxy-groups': [
      {
        'name': warpEntrySelector,
        'type': 'select',
        'proxies': [warpAutomaticGroup, ...hops],
      },
      ...importedGroups,
      for (final group in groups)
        if (group['name'] == warpAutomaticGroup)
          {
            'name': warpAutomaticGroup,
            'type': 'url-test',
            'proxies': hops,
            for (final key in ['url', 'interval', 'tolerance', 'lazy'])
              if (group.containsKey(key)) key: group[key],
          }
        else if (group['name'] == warpExitSelector || group['name'] == 'GLOBAL')
          selector(group['name'] as String)
        else
          group,
      if (!groups.any((g) => g['name'] == 'GLOBAL')) selector('GLOBAL'),
    ],
  };
}

Map<String, Map> _subscriptionGroups(
  Map<String, dynamic> source,
  Set<String> nodes,
  Set<String> providers,
) {
  final groups = <String, Map>{
    for (final group in source['proxy-groups'] as List? ?? const [])
      if (group is Map &&
          group['name'] is String &&
          const {
            'select',
            'url-test',
            'fallback',
            'load-balance',
          }.contains(group['type']))
        group['name'] as String: group,
  };
  final parents = <String, List<String>>{};
  final reachable = <String>{};
  for (final entry in groups.entries) {
    final group = entry.value;
    final refs = (group['proxies'] as List? ?? const []).whereType<String>();
    for (final ref in refs.where(groups.containsKey)) {
      (parents[ref] ??= []).add(entry.key);
    }
    if (refs.any(nodes.contains) ||
        (group['use'] as List? ?? const []).any(providers.contains) ||
        nodes.isNotEmpty &&
            (group['include-all'] == true ||
                group['include-all-proxies'] == true) ||
        providers.isNotEmpty &&
            (group['include-all'] == true ||
                group['include-all-providers'] == true)) {
      reachable.add(entry.key);
    }
  }
  final queue = reachable.toList();
  for (var i = 0; i < queue.length; i++) {
    for (final parent in parents[queue[i]] ?? const <String>[]) {
      if (reachable.add(parent)) queue.add(parent);
    }
  }
  // A routing group containing only DIRECT or REJECT is not a personal exit.
  groups.removeWhere((name, _) => !reachable.contains(name));
  return groups;
}

// A backtick separates expressions in mihomo's group filters.
String _regexName(String name) => RegExp.escape(name).replaceAll('`', r'\x60');

String _exactNames(Iterable<String> names) =>
    '^(?:${names.map(_regexName).join('|')})\$';

Map<String, dynamic> _providerOverride(
  Map? source,
  String provider,
  Set<String> taken,
) {
  final overrides = Map<String, dynamic>.from(source ?? {})
    ..remove('override-expr');
  // Keep the provider's public names (and anchored region filters) intact.
  // Only put a refreshed node in a separate namespace if its final name
  // would shadow a managed adapter, group, or an explicitly imported node.
  final before = overrides.remove('additional-prefix') as String? ?? '';
  final after = overrides.remove('additional-suffix') as String? ?? '';
  var namespace = '[$provider] ';
  while (taken.any((n) => n.startsWith(namespace))) {
    namespace = '·$namespace';
  }
  String literal(String s) => s.replaceAll(r'$', r'$$');
  return {
    ...overrides,
    'proxy-name': [
      ...?overrides['proxy-name'] as List?,
      if (before.isNotEmpty || after.isNotEmpty)
        {
          'pattern': r'(?s)\A(.*)\z',
          'target': '${literal(before)}${r'$1'}${literal(after)}',
        },
      {
        'pattern':
            '${_exactNames(taken)}|^(?:${_regexName(namespace)})(?s:.*)\$',
        'target': '${literal(namespace)}${r'$0'}',
      },
    ],
    'dialer-proxy': warpEntrySelector,
  };
}
