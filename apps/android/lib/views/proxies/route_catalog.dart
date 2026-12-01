import 'dart:collection';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/warp_exit.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../profiles/warp_exit.dart';
import 'card.dart';

enum RouteSource { warp, subscription }

const _all = '';

class RouteIndex {
  RouteIndex(List<Group> groups, this.root)
    : byName = {for (final group in groups) group.name: group} {
    final queue = Queue<String>()..add(root);
    final seen = {root};
    while (queue.isNotEmpty) {
      final parent = queue.removeFirst();
      for (final member in byName[parent]?.all ?? const <Proxy>[]) {
        if (reservedProxyNames.contains(member.name)) continue;
        if (byName.containsKey(member.name)) {
          if (!seen.add(member.name)) continue;
          parents[member.name] = parent;
          groupNames.add(member.name);
          queue.add(member.name);
        } else {
          leaves.putIfAbsent(member.name, () => member);
          parents.putIfAbsent(member.name, () => parent);
        }
      }
    }
  }
  final String root;
  final Map<String, Group> byName;
  final parents = <String, String>{};
  final groupNames = <String>[];
  final leaves = <String, Proxy>{};

  Iterable<Proxy> leavesUnder(Iterable<String> groups) sync* {
    final queue = Queue.of(groups);
    final seen = <String>{};
    while (queue.isNotEmpty) {
      final name = queue.removeFirst();
      if (!seen.add(name)) continue;
      if (leaves[name] case final leaf?) {
        yield leaf;
      } else {
        queue.addAll(byName[name]?.all.map((p) => p.name) ?? const <String>[]);
      }
    }
  }

  String? selectedLeafGroup(Map<String, String> picks) {
    var group = root;
    final seen = <String>{};
    while (seen.add(group)) {
      final next = byName[group]?.getCurrentSelectedName(picks[group] ?? '');
      if (next == null || !byName.containsKey(next)) break;
      group = next;
    }
    return group == root ? null : group;
  }
}

class RouteCatalog extends ConsumerStatefulWidget {
  const RouteCatalog({
    super.key,
    this.source,
    this.initialGroup,
    this.originalView,
  });
  final RouteSource? source;
  final String? initialGroup;
  final WidgetBuilder? originalView;
  @override
  ConsumerState<RouteCatalog> createState() => _RouteCatalogState();
}

class _RouteCatalogState extends ConsumerState<RouteCatalog> {
  late RouteSource source = widget.source ?? RouteSource.subscription;
  late String? focused = widget.initialGroup;
  final search = TextEditingController();
  late final ScrollController groupsScroll;
  late final ScrollController nodesScroll;
  @override
  void initState() {
    super.initState();
    groupsScroll = sheetScrollController(context);
    nodesScroll = sheetScrollController(context);
  }

  String query = '';
  bool choosingGroup = false;
  ProxiesSortType sort = ProxiesSortType.none;
  List<Group>? lastGroups;
  final indexes = <String, RouteIndex>{};
  RouteIndex indexFor(List<Group> groups, String root) {
    if (!identical(groups, lastGroups)) {
      indexes.clear();
      lastGroups = groups;
    }
    return indexes.putIfAbsent(root, () => RouteIndex(groups, root));
  }

  @override
  void dispose() {
    groupsScroll.dispose();
    nodesScroll.dispose();
    search.dispose();
    super.dispose();
  }

  void switchSource(RouteSource value) {
    search.clear();
    setState(() {
      source = value;
      focused = null;
      query = '';
      choosingGroup = false;
    });
  }

  void browse(String name) {
    search.clear();
    setState(() {
      focused = name;
      query = '';
      choosingGroup = false;
    });
  }

  void pick(RouteIndex tree, String group, Proxy member) {
    final action = ref.read(proxiesActionProvider.notifier);
    var child = member.name;
    var parent = group.isEmpty ? tree.parents[child] ?? tree.root : group;
    while (true) {
      final type = tree.byName[parent]?.type;
      if (type == GroupType.LoadBalance) {
        // Load balancing chooses per connection. An explicit endpoint can be
        // selected directly from the subscription root.
        if (!tree.leaves.containsKey(member.name)) {
          browse(member.name);
          return;
        }
        action.changeProxyDebounce(tree.root, member.name);
        break;
      }
      final active = ref.read(selectedProxyNameProvider(parent));
      if (active != child ||
          type?.isComputedSelected == true &&
              ref.read(proxyNameProvider(parent)) != child) {
        action.changeProxyDebounce(parent, child);
      }
      if (parent == tree.root) break;
      child = parent;
      parent = tree.parents[child] ?? tree.root;
    }
    if (widget.source != null) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final groups = ref.watch(groupsProvider);
    final exitRoot =
        ref.watch(patchClashConfigProvider.select((v) => v.mode == Mode.global))
        ? 'GLOBAL'
        : warpExitSelector;
    final subs = indexFor(groups, exitRoot);
    final warp = indexFor(groups, warpEntrySelector);
    final first = source == RouteSource.warp;
    final tree = first ? warp : subs;
    final picks = ref.watch(selectedMapProvider);
    final group = first
        ? warpEntrySelector
        : (focused == _all || tree.groupNames.contains(focused)
              ? focused!
              : tree.selectedLeafGroup(picks) ?? _all);
    final profileName = ref.watch(
      currentProfileProvider.select((p) => p?.realLabel ?? ''),
    );
    final selected = ref
        .watch(realSelectedProxyStateProvider(tree.root))
        .proxyName;
    final selectedDirect = ref.watch(selectedProxyNameProvider(tree.root));
    final searching = query.trim().isNotEmpty;
    final needle = query.trim().toLowerCase();
    bool matches(String s) => s.toLowerCase().contains(needle);
    final searchedGroups = searching && !first
        ? tree.groupNames.where(matches).toList()
        : const <String>[];
    final searchLeaves = <String, Proxy>{};
    if (searching) {
      for (final p in tree.leaves.values) {
        if (matches(p.name) || matches(p.type)) searchLeaves[p.name] = p;
      }
      for (final p in tree.leavesUnder(searchedGroups)) {
        searchLeaves[p.name] = p;
      }
    }
    final nodes = searching
        ? searchLeaves.values.toList()
        : group.isEmpty
        ? tree.leaves.values.toList()
        : [
            ...?tree.byName[group]?.all.where(
              (p) => !reservedProxyNames.contains(p.name),
            ),
          ];
    if (sort == ProxiesSortType.name) {
      nodes.sort((a, b) => a.name.compareTo(b.name));
    }
    if (sort == ProxiesSortType.delay) {
      final url = ref.watch(patchClashConfigProvider.select((v) => v.testUrl));
      final delays = ref.watch(delayDataSourceProvider)[url] ?? {};
      int rank(String name) {
        final d = delays[name];
        return d == null || d <= 0 ? 999999 : d;
      }

      nodes.sort((a, b) => rank(a.name).compareTo(rank(b.name)));
    }
    final picker = widget.source != null;
    return Scaffold(
      title: picker
          ? (first ? l.catalogChooseEntry : l.catalogChooseExit)
          : l.proxies,
      actions: [
        if (!first)
          _ActionText(
            glyph: AppGlyphs.add,
            label: l.catalogAdd,
            onTap: () => showWarpExitForm(context, ref),
          ),
      ],
      menuItems: [
        if (!picker && widget.originalView != null)
          PopupMenuItem(
            label: l.catalogOriginal,
            glyph: AppGlyphs.layers,
            onPressed: () =>
                showNestedSheet<void>(context, builder: widget.originalView!),
          ),
      ],
      body: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 736;
          final colors = context.colorScheme;
          final d = DashboardColors.of(context);
          final rail = !first && wide;
          final title = searching
              ? l.catalogResults
              : first
              ? l.catalogWarpBrand
              : group.isEmpty
              ? l.catalogAll
              : group;
          final groupItems = [
            _all,
            ...tree.groupNames.where((n) => tree.byName[n]?.hidden != true),
          ];
          final actualGroup = tree.byName[group];
          Widget groupTile(String name) {
            final active = !searching && group == name;
            final count = name.isEmpty
                ? tree.leaves.length
                : tree.byName[name]?.all.length ?? 0;
            return Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: PressSurface(
                key: ValueKey('category-$name'),
                onPressed: () => browse(name),
                selected: active,
                fill: active
                    ? colors.primary.withValues(alpha: .14)
                    : const Color(0x00000000),
                shape: AppShape.all(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 11,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: EmojiText(
                          name.isEmpty ? l.catalogAll : name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle.subheadline
                              .of(context, emphasized: active)
                              .copyWith(
                                color: active
                                    ? colors.primary
                                    : colors.onSurface,
                              ),
                        ),
                      ),
                      Text(
                        '$count',
                        style: AppTextStyle.caption1
                            .of(context)
                            .copyWith(
                              color: active
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          Widget groupRail() => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 13, 12, 9),
                child: Row(
                  children: [
                    GlyphIcon(
                      AppGlyphs.layers,
                      size: 15,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        profileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.callout.of(
                          context,
                          emphasized: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PrismListView(
                  controller: groupsScroll,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 5,
                  ),
                  itemCount: groupItems.length,
                  itemBuilder: (_, i) => groupTile(groupItems[i]),
                ),
              ),
            ],
          );
          Widget rowProxy(Proxy p) {
            final targetGroup = searching || group.isEmpty
                ? tree.parents[p.name] ?? tree.root
                : group;
            final selectedNow = first
                ? p.name == selectedDirect
                : p.name == selected ||
                      (tree.byName.containsKey(p.name) &&
                          p.name ==
                              tree.byName[targetGroup]?.getCurrentSelectedName(
                                picks[targetGroup] ?? '',
                              ));
            return ProxyCard(
              key: ValueKey('choose-${p.name}'),
              groupName: targetGroup,
              groupType: tree.byName[targetGroup]?.type ?? GroupType.Selector,
              proxy: p,
              testUrl: tree.byName[targetGroup]?.testUrl,
              type: ProxyCardType.compact,
              catalogSelected: selectedNow,
              onCatalogPick: () => pick(tree, targetGroup, p),
            );
          }

          final result = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 14, 10, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle.title3.of(
                              context,
                              emphasized: true,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${first
                                ? 'MASQUE'
                                : actualGroup != null && !searching
                                ? actualGroup.type.name
                                : profileName}  ·  ${first && !searching ? tree.leaves.length : nodes.length} ${l.nodes}',
                            style: DashboardText.label(context),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    PopupAnchor(
                      targetBuilder: (open) => _ActionText(
                        glyph: AppGlyphs.sort,
                        label: l.sort,
                        onTap: open,
                      ),
                      popupBuilder: (_) => PopupMenu(
                        items: [
                          for (final v in ProxiesSortType.values)
                            PopupMenuItem(
                              label: v == ProxiesSortType.none
                                  ? l.defaultText
                                  : v == ProxiesSortType.delay
                                  ? l.delay
                                  : l.name,
                              checked: sort == v,
                              onPressed: () => setState(() => sort = v),
                            ),
                        ],
                      ),
                    ),
                    if (wide)
                      _ActionText(
                        glyph: AppGlyphs.bolt,
                        label: l.delayTest,
                        onTap: () => ref
                            .read(proxiesActionProvider.notifier)
                            .delayTest(nodes, actualGroup?.testUrl),
                      ),
                  ],
                ),
              ),
              if (searching && searchedGroups.isNotEmpty)
                SizedBox(
                  height: 39,
                  child: PrismListView(
                    scrollDirection: Axis.horizontal,
                    gap: 5,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    itemCount: searchedGroups.length,
                    itemBuilder: (_, i) => _ActionText(
                      glyph: AppGlyphs.layers,
                      label: searchedGroups[i],
                      onTap: () => browse(searchedGroups[i]),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 7),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l.catalogNode,
                        style: DashboardText.label(context),
                      ),
                    ),
                    SizedBox(
                      width: 78,
                      child: Text(
                        l.protocol,
                        style: DashboardText.label(context),
                      ),
                    ),
                    SizedBox(
                      width: 65,
                      child: Text(
                        l.delay,
                        textAlign: TextAlign.end,
                        style: DashboardText.label(context),
                      ),
                    ),
                    const SizedBox(width: 29),
                  ],
                ),
              ),
              Container(
                height: 1,
                color: colors.onSurface.withValues(alpha: .08),
              ),
              Expanded(
                child: nodes.isEmpty
                    ? Center(
                        child: Text(
                          l.noSearchResults,
                          style: DashboardText.cardTitle(context),
                        ),
                      )
                    : PrismListView(
                        key: ValueKey((source, group, searching)),
                        controller: nodesScroll,
                        itemExtent: 44,
                        padding: const EdgeInsets.symmetric(
                          vertical: 5,
                          horizontal: 6,
                        ),
                        itemCount: nodes.length,
                        itemBuilder: (_, i) => Column(
                          children: [
                            Expanded(child: rowProxy(nodes[i])),
                            Container(
                              height: 1,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              color: colors.onSurface.withValues(alpha: .045),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          );
          return Padding(
            padding: EdgeInsets.fromLTRB(
              wide ? 20 : 12,
              context.contentTopPadding,
              wide ? 22 : 12,
              12,
            ),
            child: Column(
              children: [
                if (!picker) ...[
                  Row(
                    children: [
                      _SourceTab(
                        title: l.catalogWarp,
                        count: warp.leaves.length,
                        glyph: AppGlyphs.vpn,
                        active: first,
                        onTap: () => switchSource(RouteSource.warp),
                      ),
                      const SizedBox(width: 10),
                      _SourceTab(
                        title: l.catalogSubs,
                        count: subs.leaves.length,
                        glyph: AppGlyphs.layers,
                        active: !first,
                        onTap: () => switchSource(RouteSource.subscription),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    if (!wide && !first) ...[
                      _ActionText(
                        glyph: AppGlyphs.layers,
                        label: choosingGroup ? l.done : l.proxyGroup,
                        onTap: () =>
                            setState(() => choosingGroup = !choosingGroup),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: SearchField(
                        key: ValueKey('find-${source.name}'),
                        controller: search,
                        fill: picker ? d.tone : d.card,
                        height: 40,
                        hintText: first ? l.catalogFindWarp : l.catalogFind,
                        onChanged: (s) => setState(() {
                          query = s;
                          choosingGroup = false;
                        }),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Container(
                    decoration: ShapeDecoration(
                      color: d.card,
                      shape: AppShape.all(20),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: !wide && choosingGroup
                        ? groupRail()
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (rail) ...[
                                SizedBox(width: 177, child: groupRail()),
                                Container(
                                  width: 1,
                                  color: colors.onSurface.withValues(
                                    alpha: .07,
                                  ),
                                ),
                              ],
                              Expanded(child: result),
                            ],
                          ),
                  ),
                ),
                if (!picker && selectedDirect != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 10, 6, 0),
                    child: Row(
                      children: [
                        GlyphIcon(
                          AppGlyphs.checkCircle,
                          size: 15,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          l.catalogCurrent,
                          style: DashboardText.label(context),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: EmojiText(
                            selected,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle.footnote.of(
                              context,
                              emphasized: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ActionText extends StatelessWidget {
  const _ActionText({
    required this.glyph,
    required this.label,
    required this.onTap,
  });
  final Glyph glyph;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => PressSurface(
    fill: const Color(0x00000000),
    shape: AppShape.all(9),
    onPressed: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlyphIcon(
            glyph,
            size: 15,
            color: context.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTextStyle.footnote.of(context, emphasized: true),
          ),
        ],
      ),
    ),
  );
}

class _SourceTab extends StatelessWidget {
  const _SourceTab({
    required this.title,
    required this.count,
    required this.glyph,
    required this.active,
    required this.onTap,
  });
  final String title;
  final int count;
  final Glyph glyph;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = context.colorScheme;
    final ink = active ? c.primary : c.onSurfaceVariant;
    return PressSurface(
      key: ValueKey('tab-$title'),
      selected: active,
      onPressed: onTap,
      shape: AppShape.all(8),
      fill: const Color(0x00000000),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              width: 2,
              color: active ? ink : const Color(0x00000000),
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GlyphIcon(glyph, size: 17, color: ink),
            const SizedBox(width: 7),
            Text(
              title,
              style: AppTextStyle.callout
                  .of(context, emphasized: true)
                  .copyWith(color: ink),
            ),
            const SizedBox(width: 6),
            Text(
              '$count',
              style: AppTextStyle.caption1.of(context).copyWith(color: ink),
            ),
          ],
        ),
      ),
    );
  }
}
