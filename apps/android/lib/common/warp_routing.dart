import 'dart:convert';
import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/interface.dart';
import 'package:fl_clash/core/method.dart';
import 'package:flutter/foundation.dart';

enum WarpBlockMode { builtin, custom, off }

class WarpRouting {
  const WarpRouting({
    this.campus = const ['edu.cn', '202.204.48.66/32'],
    this.mode = WarpBlockMode.builtin,
    this.domains = const [],
  });

  final List<String> campus;
  final WarpBlockMode mode;
  final List<String> domains;

  static const key = 'x-flux6-routing';

  factory WarpRouting.fromProfile(Map<String, Object?>? profile) {
    final saved = profile?[key];
    if (saved == null) return const WarpRouting();
    final value = saved as Map;
    return WarpRouting(
      campus: List<String>.from(value['campus'] as List),
      mode: WarpBlockMode.values.byName(value['mode'] as String),
      domains: List<String>.from(value['domains'] as List),
    );
  }

  // The bundled list can change on upgrade. Remove the rules actually written
  // by the previous version when replacing or turning off that list.
  WarpRouting renderedPolicy(Map<String, Object?>? source) {
    final settings = source?[key];
    // The pre-editor template wrote the built-in blocklist but no campus rules.
    if (settings == null) return const WarpRouting(campus: []);
    if (mode == WarpBlockMode.builtin &&
        settings is Map &&
        settings['builtinDomains'] is List) {
      return WarpRouting(
        campus: campus,
        mode: WarpBlockMode.custom,
        domains: List<String>.from(settings['builtinDomains'] as List),
      );
    }
    return this;
  }

  bool sameAs(WarpRouting other) =>
      mode == other.mode &&
      listEquals(campus, other.campus) &&
      listEquals(domains, other.domains);

  Map<String, Object?> toJson() => {
    'campus': campus,
    'mode': mode.name,
    'domains': domains,
  };

  Future<List<String>> rules(CoreHandlerInterface core) async =>
      List<String>.from(
        await core.invokeMethod(
              method: CoreMethod.freeV6Rules,
              arguments: toJson(),
            )
            as List,
      );
}

typedef WarpSource = ({String text, Map<String, Object?> document});

Future<WarpSource?> readWarpSource(int? id) async {
  if (id == null) return null;
  final path = await appPath.getProfilePath(id.toString());
  return compute(_readWarpSource, path);
}

WarpSource? _readWarpSource(String path) {
  final file = File(path);
  if (!file.existsSync()) return null;
  final text = file.readAsStringSync();
  return (text: text, document: loadPlainYaml(text) as Map<String, Object?>);
}

Map<String, Object?> withWarpRouting(
  Map<String, Object?> source,
  WarpRouting policy,
  List<String> oldRules,
  List<String> newRules,
) {
  final remaining = oldRules.toSet();
  final rules = (source['rules'] as List? ?? const []).cast<String>();
  return {
    ...source,
    WarpRouting.key: {
      ...policy.toJson(),
      if (policy.mode == WarpBlockMode.builtin)
        'builtinDomains': [
          for (final rule in newRules)
            if (rule.endsWith(',REJECT')) rule.split(',')[1],
        ],
    },
    'rules': [
      ...newRules,
      for (final rule in rules)
        if (!remaining.remove(rule)) rule,
    ],
  };
}

/// Refresh only the factory WARP nodes. Extensions, manual rules and the
/// groups or providers those rules use belong to the existing profile.
Map<String, Object?> refreshWarpNodes(
  Map<String, Object?> source,
  Map<String, Object?> generated,
) {
  final replacements = {
    for (final node in (generated['proxies'] as List).cast<Map>())
      node['name']: node,
  };
  final oldNodes = (source['proxies'] as List).cast<Map>();
  final names = {for (final node in oldNodes) node['name']};
  return {
    ...generated,
    ...source,
    'proxies': [
      for (final node in oldNodes)
        if (node['type'] == 'masque')
          replacements[node['name']] ?? node
        else
          node,
      for (final entry in replacements.entries)
        if (!names.contains(entry.key)) entry.value,
    ],
  };
}

// Only retire stock definitions when the rest of the routing table still
// matches the factory layout. Hand-edited tables keep their dependencies.
Future<void> compactLegacyWarpRules(
  Map<String, Object?> profile,
  List<String> managed,
  CoreHandlerInterface core,
) async {
  final providers = profile['rule-providers'];
  if (providers is! Map || !providers.containsKey('rule00')) return;
  final urls = List<String>.from(
    await core.invokeMethod(method: CoreMethod.freeV6LegacyProviders) as List,
  );
  if (providers.length != urls.length) return;
  final stockRules = <String>[];
  final retired = <String>{};
  for (final (index, url) in urls.indexed) {
    final name = 'rule${index.toString().padLeft(2, '0')}';
    final definition = providers[name];
    if (definition is! Map ||
        !mapEquals(definition, {
          'type': 'http',
          'behavior': 'classical',
          'format': 'text',
          'interval': 86400,
          'url': url,
          'path': './ruleset/$name.list',
        })) {
      return;
    }
    final ad = url.endsWith('/BanAD.list');
    if (!ad) retired.add(name);
    stockRules.add('RULE-SET,$name,${ad ? "🛑 全球拦截" : "🚀 节点选择"}');
  }
  final tail = ['GEOIP,LAN,DIRECT,no-resolve', 'MATCH,🚀 节点选择'];
  if (!listEquals(profile['rules'] as List?, [
    ...managed,
    ...stockRules,
    ...tail,
  ])) {
    return;
  }
  final otherSections = Map.of(profile)
    ..remove('rules')
    ..remove('rule-providers');
  if (RegExp(r'\brule\d\d\b').hasMatch(jsonEncode(otherSections))) return;
  profile['rule-providers'] = Map.of(providers)
    ..removeWhere((key, _) => retired.contains(key));
  profile['rules'] = [
    ...managed,
    for (final rule in stockRules)
      if (!retired.contains(rule.split(',')[1])) rule,
    ...tail,
  ];
}
