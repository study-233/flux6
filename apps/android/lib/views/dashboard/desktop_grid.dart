import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'edit.dart';
import 'layout.dart';
import 'style.dart';
import 'widget_registry.dart';
import 'widgets/widgets.dart';

class DesktopCardGrid extends ConsumerStatefulWidget {
  const DesktopCardGrid({
    super.key,
    required this.platform,
    required this.columns,
    required this.columnWidth,
    required this.gap,
    required this.availableHeight,
    required this.editing,
    required this.onEdit,
  });
  final SupportPlatform platform;
  final int columns;
  final double columnWidth, gap, availableHeight;
  final bool editing;
  final VoidCallback onEdit;

  @override
  ConsumerState<DesktopCardGrid> createState() => _DesktopCardGridState();
}

class _GridDrag {
  _GridDrag(this.card, this.layout, this.anchor, this.pointer) : target = card;
  final DashboardWidget card;
  // Hit-test the slots as they stood at pickup. Moving neighbours must not
  // move the target back under a stationary pointer and oscillate.
  final _CardLayout layout;
  final Offset anchor;
  Offset pointer;
  DashboardWidget? target;
}

class _DesktopCardGridState extends ConsumerState<DesktopCardGrid>
    with TickerProviderStateMixin {
  final _keys = <DashboardWidget, GlobalKey>{};
  final _gridKey = GlobalKey();
  final _position = ValueNotifier<Offset?>(null);
  final _entering = <DashboardWidget>{};
  final _leaving = <DashboardWidget, Rect>{};
  late final _sway = AnimationController(
    vsync: this,
    duration: dashboardSwayPeriod,
  );
  late final _lift = AnimationController(vsync: this);
  EdgeDraggingAutoScroller? _scroller;
  _GridDrag? _drag;
  DashboardWidget? _lifted;

  bool _eligible(DashboardWidget card) =>
      card.inDesktopGrid && card.platforms.contains(widget.platform);

  void _change(void Function(List<DashboardWidget>) change) {
    ref.read(appSettingProvider.notifier).update((state) {
      final shown = state.dashboardWidgets.where(_eligible).toList();
      change(shown);
      return state.copyWith(
        dashboardWidgets: mergeDashboardCards(
          state.dashboardWidgets,
          shown,
          _eligible,
        ),
      );
    });
  }

  void _reorder(
    List<DashboardWidget> order,
    DashboardWidget card,
    DashboardWidget target,
  ) {
    final to = order.indexOf(target);
    if (to >= 0 && order.remove(card)) order.insert(to, card);
  }

  void _add(DashboardWidget card) {
    setState(() {
      if (_leaving.remove(card) == null) _entering.add(card);
    });
    _change((shown) {
      if (!shown.contains(card)) shown.add(card);
    });
  }

  void _remove(DashboardWidget card, Rect bounds) {
    setState(() => _leaving[card] = bounds);
    _change((shown) => shown.remove(card));
  }

  void _settled(DashboardWidget card) {
    if (!mounted) return;
    setState(() {
      _entering.remove(card);
      _leaving.remove(card);
    });
  }

  Offset _local(Offset pointer) {
    final grid = _gridKey.currentContext!.findRenderObject()! as RenderBox;
    final p = grid.globalToLocal(pointer);
    return Directionality.of(context) == TextDirection.rtl
        ? Offset(grid.size.width - p.dx, p.dy)
        : p;
  }

  void _pick(DashboardWidget card, Offset global, _CardLayout layout) {
    if (_drag != null || _leaving.containsKey(card)) return;
    final bounds = layout.rects[card]!;
    _position.value = bounds.topLeft;
    setState(() {
      _drag = _GridDrag(card, layout, _local(global) - bounds.topLeft, global);
      _lifted = card;
    });
    _lift.forward();
  }

  void _follow() {
    final drag = _drag;
    if (!mounted || drag == null) return;
    final p = _local(drag.pointer);
    _position.value = p - drag.anchor;
    final grid = _gridKey.currentContext!.findRenderObject()! as RenderBox;
    DashboardWidget? target;
    if ((Offset.zero & grid.size).contains(p)) {
      var distance = double.infinity;
      for (final slot in drag.layout.rects.entries) {
        // A drop in the small gutter belongs to the nearest card.
        final r = slot.value;
        final nearest = Offset(
          p.dx.clamp(r.left, r.right),
          p.dy.clamp(r.top, r.bottom),
        );
        final d = (p - nearest).distanceSquared;
        if (d < distance) {
          distance = d;
          target = slot.key;
        }
      }
    }
    if (drag.target != target) setState(() => drag.target = target);
  }

  void _update(DashboardWidget card, Offset global) {
    final drag = _drag;
    if (drag == null || drag.card != card) return;
    drag.pointer = global;
    _follow();
    _scroller ??= EdgeDraggingAutoScroller(
      Scrollable.of(context),
      velocityScalar: 15,
      onScrollViewScrolled: _follow,
    );
    _scroller!.startAutoScrollIfNecessary(
      Rect.fromCenter(center: global, width: 1, height: 80),
    );
  }

  void _drop(DashboardWidget card, {required bool commit}) {
    final drag = _drag;
    if (drag == null || drag.card != card) return;
    _scroller?.stopAutoScroll();
    final target = drag.target;
    if (commit && target != null && target != card) {
      _change((shown) => _reorder(shown, card, target));
    }
    setState(() => _drag = null);
    _lift.reverse().then((_) {
      if (mounted && _drag == null && _lifted == card) {
        setState(() => _lifted = null);
      }
    });
  }

  void _syncMotion() {
    _lift.duration = context.motionDuration(dashboardMoveDuration);
    if (widget.editing && !context.disableAnimations) {
      if (!_sway.isAnimating) _sway.repeat();
    } else {
      _sway.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didUpdateWidget(DesktopCardGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.editing ||
        oldWidget.columns != widget.columns ||
        oldWidget.columnWidth != widget.columnWidth) {
      _scroller?.stopAutoScroll();
      _drag = null;
      _lifted = null;
      _lift.reset();
    }
    if (!widget.editing) {
      _entering.clear();
      _leaving.clear();
    }
    _syncMotion();
  }

  @override
  void dispose() {
    _scroller?.stopAutoScroll();
    _sway.dispose();
    _lift.dispose();
    _position.dispose();
    super.dispose();
  }

  Widget _handle(
    DashboardWidget card,
    List<DashboardWidget> cards,
    _CardLayout layout,
    Widget child,
  ) {
    final index = cards.indexOf(card);
    final touch = widget.platform == SupportPlatform.Android;
    return Semantics(
      label: card.label(context),
      onDecrease: index > 0
          ? () => _change((order) => _reorder(order, card, cards[index - 1]))
          : null,
      onIncrease: index >= 0 && index + 1 < cards.length
          ? () => _change((order) => _reorder(order, card, cards[index + 1]))
          : null,
      child: MouseRegion(
        cursor: _drag?.card == card
            ? SystemMouseCursors.grabbing
            : SystemMouseCursors.grab,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down,
          onPanStart: touch
              ? null
              : (d) => _pick(card, d.globalPosition, layout),
          onPanUpdate: touch ? null : (d) => _update(card, d.globalPosition),
          onPanEnd: touch ? null : (_) => _drop(card, commit: true),
          onPanCancel: touch ? null : () => _drop(card, commit: false),
          onLongPressStart: touch
              ? (d) => _pick(card, d.globalPosition, layout)
              : null,
          onLongPressMoveUpdate: touch
              ? (d) => _update(card, d.globalPosition)
              : null,
          onLongPressEnd: touch ? (_) => _drop(card, commit: true) : null,
          onLongPressCancel: touch ? () => _drop(card, commit: false) : null,
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cards = ref
        .watch(appSettingProvider.select((s) => s.dashboardWidgets))
        .where(_eligible)
        .toList();
    final density = DashboardDensityScope.of(context);
    final scale = DashboardDensityScope.scaleOf(context);
    final arranged = [...cards];
    final drag = _drag;
    if (drag != null && drag.target != null) {
      _reorder(arranged, drag.card, drag.target!);
    }
    final layout = _CardLayout(
      arranged,
      widget.columns,
      widget.columnWidth,
      widget.gap,
      widget.availableHeight,
      density,
      scale,
      tablesDuringDrag: drag?.layout.tables,
    );
    final labels = context.appLocalizations;
    final addable = DashboardWidget.values.where(
      (card) => _eligible(card) && !cards.contains(card),
    );
    Widget tile(DashboardWidget card, Rect bounds, bool tables) =>
        switch (card) {
          DashboardWidget.connectionStats when tables =>
            const ConnectionsTableCard(),
          DashboardWidget.proxyGroups
              when !tables ||
                  bounds.height < connectionsTableMinHeight(density, scale) =>
            const ProxyGroupsSummaryCard(),
          DashboardWidget.serviceStatus => ServiceStatusCard(
            columns: bounds.width >= 290 * scale ? 2 : 1,
          ),
          _ => card.card,
        };
    final slots = {..._leaving, ...layout.rects};
    final paintOrder = slots.keys.toList();
    if (paintOrder.remove(_lifted)) paintOrder.add(_lifted!);
    final moveTime = widget.editing
        ? context.motionDuration(dashboardMoveDuration)
        : Duration.zero;
    Widget cell(DashboardWidget card) {
      final slot = slots[card]!;
      final moving = drag?.card == card;
      final size = moving ? drag!.layout.rects[card]!.size : slot.size;
      Widget content = RepaintBoundary(
        key: _keys.putIfAbsent(card, GlobalKey.new),
        child: tile(
          card,
          moving ? drag!.layout.rects[card]! : slot,
          moving ? drag!.layout.tables : layout.tables,
        ),
      );
      if (widget.editing) {
        final live = content;
        content = DashboardCardPresence(
          entering: _entering.contains(card),
          leaving: _leaving.containsKey(card),
          revealPadding: EdgeInsets.only(
            top: context.contentTopPadding,
            bottom: 24,
          ),
          onSettled: () => _settled(card),
          child: RepaintBoundary(
            child: DashboardCardSway(
              sway: _lifted == card || context.disableAnimations
                  ? kAlwaysDismissedAnimation
                  : _sway,
              seed: card.index,
              child: Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.none,
                children: [
                  ExcludeFocus(child: IgnorePointer(child: live)),
                  if (_drag == null && !_leaving.containsKey(card))
                    PositionedDirectional(
                      top: 0,
                      end: 0,
                      child: DashboardRemoveButton(
                        item: card,
                        onPressed: () => _remove(card, slot),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
        content = DashboardLiftedCard(
          animation: _lifted == card ? _lift : kAlwaysDismissedAnimation,
          child: content,
        );
        // Keep the gesture recognizer outside the transforms while its card
        // moves. The remove button inside can still win a short tap.
        content = IgnorePointer(
          ignoring: _leaving.containsKey(card),
          child: Listener(
            onPointerCancel: (_) => _drop(card, commit: false),
            child: _handle(card, cards, layout, content),
          ),
        );
      }
      return ValueListenableBuilder<Offset?>(
        key: ValueKey(card),
        valueListenable: moving
            ? _position
            : const AlwaysStoppedAnimation<Offset?>(null),
        child: SizedBox.fromSize(size: size, child: content),
        builder: (_, position, child) => AnimatedPositionedDirectional(
          start: position?.dx ?? slot.left,
          top: position?.dy ?? slot.top,
          duration: moving ? Duration.zero : moveTime,
          curve: Curves.easeOutCubic,
          child: child!,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: widget.gap,
      children: [
        if (slots.isNotEmpty)
          SizedBox(
            height: slots.values.map((r) => r.bottom).reduce(math.max),
            child: Stack(
              key: _gridKey,
              clipBehavior: Clip.none,
              children: [
                if (drag != null &&
                    drag.target != null &&
                    layout.rects.containsKey(drag.card))
                  PositionedDirectional(
                    start: layout.rects[drag.card]!.left,
                    top: layout.rects[drag.card]!.top,
                    width: layout.rects[drag.card]!.width,
                    height: layout.rects[drag.card]!.height,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: context.colorScheme.primary.withValues(
                          alpha: 0.08,
                        ),
                        shape: AppShape.all(DashboardCorner.desktopCard)
                            .copyWith(
                              side: BorderSide(
                                color: context.colorScheme.primary.withValues(
                                  alpha: 0.4,
                                ),
                              ),
                            ),
                      ),
                    ),
                  ),
                for (final card in paintOrder) cell(card),
              ],
            ),
          )
        else if (!widget.editing)
          Center(
            child: TextButton.icon(
              onPressed: widget.onEdit,
              icon: const GlyphIcon(AppGlyphs.add),
              label: Text(labels.dashboardAddCard),
            ),
          ),
        if (widget.editing && addable.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DashboardSectionLabel(labels.dashboardAddableSection),
              Wrap(
                spacing: widget.gap,
                runSpacing: 8,
                children: [
                  for (final card in addable)
                    SizedBox(
                      width: widget.columnWidth,
                      child: DashboardAddRow(
                        item: card,
                        onAdd: () => _add(card),
                      ),
                    ),
                ],
              ),
            ],
          ),
      ],
    );
  }
}

/// Lay out in saved reading order, reserving the cells under a two-row table.
/// Short windows use summaries so a scrolling page contains no scrolling table.
class _CardLayout {
  final rects = <DashboardWidget, Rect>{};
  double height = 0;
  bool tables = false;

  _CardLayout(
    List<DashboardWidget> cards,
    int columns,
    double width,
    double gap,
    double available,
    DashboardDensity density,
    double scale, {
    bool? tablesDuringDrag,
  }) {
    if (cards.isEmpty) return;
    final summary = (density.isCompact ? 112 : 120) * scale;
    final usage = (density.isCompact ? 156 : 188) * scale;
    final detail = (density.isCompact ? 152 : 176) * scale;
    final cells = <DashboardWidget, ({int x, int y, int w, int h})>{};
    final heights = <double>[];
    var widenedLastCard = false;
    void pack(bool full) {
      widenedLastCard = false;
      cells.clear();
      heights.clear();
      final occupiedUntil = List.filled(columns, 0);
      var cursor = 0;
      for (final card in cards) {
        final feed = card == DashboardWidget.connectionStats;
        final groups = card == DashboardWidget.proxyGroups;
        final wide = (full && (feed || groups)) || (columns == 2 && feed);
        var w = wide ? 2 : 1;
        final h = full && feed ? 2 : 1;
        while (true) {
          final x = cursor % columns;
          final y = cursor ~/ columns;
          if (x + w <= columns &&
              occupiedUntil.getRange(x, x + w).every((end) => end <= y)) {
            if (card == cards.last) {
              // An earlier two-row table can still occupy the next column.
              while (x + w < columns && occupiedUntil[x + w] <= y) {
                w++;
                widenedLastCard = true;
              }
            }
            cells[card] = (x: x, y: y, w: w, h: h);
            occupiedUntil.fillRange(x, x + w, y + h);
            while (heights.length < y + h) {
              heights.add(summary);
            }
            final minHeight = switch (card) {
              DashboardWidget.warpUsage || DashboardWidget.campusUsage => usage,
              DashboardWidget.connectionStats ||
              DashboardWidget.proxyGroups => summary,
              _ => detail,
            };
            heights[y] = math.max(heights[y], minHeight);
            cursor += w;
            break;
          }
          cursor++;
        }
      }
      height = heights.reduce((a, b) => a + b) + (heights.length - 1) * gap;
    }

    // Reflow can briefly need an extra row. Keep the same table presentation
    // until drop so crossing a neighbour never swaps out its live contents.
    tables = tablesDuringDrag ?? columns == 4;
    pack(tables);
    if (tablesDuringDrag == null && tables && height > available) {
      tables = false;
      pack(false);
    }
    final lastHasFeed = cells.entries.any(
      (e) =>
          (e.key == DashboardWidget.connectionStats ||
              e.key == DashboardWidget.proxyGroups) &&
          e.value.y + e.value.h == heights.length,
    );
    if (!widenedLastCard && columns == 4 && available > height && lastHasFeed) {
      final sharesRowWithMetric = cells.entries.any(
        (entry) =>
            entry.value.y == heights.length - 1 &&
            entry.key != DashboardWidget.connectionStats &&
            entry.key != DashboardWidget.proxyGroups,
      );
      final extra = sharesRowWithMetric
          ? math.min(available - height, 208 * scale - heights.last)
          : available - height;
      heights.last += extra;
      height += extra;
    }
    final offsets = [0.0];
    for (final h in heights) {
      offsets.add(offsets.last + h + gap);
    }
    for (final entry in cells.entries) {
      final cell = entry.value;
      rects[entry.key] = Rect.fromLTWH(
        cell.x * (width + gap),
        offsets[cell.y],
        cell.w * (width + gap) - gap,
        offsets[cell.y + cell.h] - offsets[cell.y] - gap,
      );
    }
  }
}
