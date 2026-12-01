import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'layout.dart';
import 'style.dart';
import 'widget_registry.dart';
import 'package:prism_ui/prism_ui.dart';

const _rowHeight = 64.0;
const _rowGap = 8.0;
const _addableTop = 14.0;
const dashboardSwayPeriod = Duration(milliseconds: 3600);
const _swaysPerLoop = [6, 7, 5];
const _swayPhaseStep = 1.7;
const _swayTurn = 0.7 * math.pi / 180;
const _swayBob = 1.25;
const dashboardMoveDuration = Duration(milliseconds: 260);
const _appearDuration = Duration(milliseconds: 200);
const _appearScale = 0.92;
const _liftGrowth = 0.03;

/// Edits the shown cards where they stand: each sways, a removable one wears
/// a remove badge, and a held card drags to a new place.
class DashboardEditor extends ConsumerStatefulWidget {
  const DashboardEditor({
    super.key,
    required this.platform,
    required this.widgets,
    required this.cardKeyOf,
    required this.padding,
    required this.gap,
    required this.onDone,
  });

  final SupportPlatform platform;
  final List<DashboardWidget> widgets;

  /// Shared with the cards outside edit mode, so each keeps its state.
  final GlobalKey Function(DashboardWidget widget) cardKeyOf;
  final EdgeInsets padding;
  final double gap;
  final VoidCallback onDone;

  @override
  ConsumerState<DashboardEditor> createState() => _DashboardEditorState();
}

class _DashboardEditorState extends ConsumerState<DashboardEditor>
    with SingleTickerProviderStateMixin {
  late final _sway = AnimationController(
    vsync: this,
    duration: dashboardSwayPeriod,
  );

  /// The saved cards and any removed one still on its way out.
  late var _cards = widget.widgets;
  final _leaving = <DashboardWidget>{};
  final _entering = <DashboardWidget>{};

  List<DashboardWidget> get _shown => [
    for (final card in _cards)
      if (!_leaving.contains(card)) card,
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.disableAnimations) {
      _sway.stop();
    } else if (!_sway.isAnimating) {
      _sway.repeat();
    }
  }

  @override
  void didUpdateWidget(DashboardEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(widget.widgets, _shown)) {
      _cards = widget.widgets;
      _leaving.clear();
      _entering.clear();
    }
  }

  @override
  void dispose() {
    _sway.dispose();
    super.dispose();
  }

  bool _editable(DashboardWidget card) =>
      card.platforms.contains(widget.platform) &&
      (widget.platform == SupportPlatform.Android || card.inDesktopGrid);

  void _save() {
    final shown = _shown;
    ref
        .read(appSettingProvider.notifier)
        .update(
          (state) => state.copyWith(
            dashboardWidgets: mergeDashboardCards(
              state.dashboardWidgets,
              shown,
              _editable,
            ),
          ),
        );
  }

  void _remove(DashboardWidget card) {
    setState(() => _leaving.add(card));
    _save();
  }

  void _add(DashboardWidget card) {
    setState(() {
      if (!_leaving.remove(card)) {
        _entering.add(card);
        _cards = [..._cards, card];
      }
    });
    _save();
  }

  void _reorder(int from, int to) {
    setState(() => _cards = _cards.copyAndReorder(from, to));
    _save();
  }

  void _settle(DashboardWidget card) {
    _entering.remove(card);
    if (mounted && _leaving.remove(card)) {
      setState(() => _cards = [..._cards]..remove(card));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cards = _cards;
    final shown = _shown;
    final addable = [
      for (final card in DashboardWidget.values)
        if (_editable(card) && !shown.contains(card)) card,
    ];
    final scale = DashboardDensityScope.scaleOf(context);
    final sway = context.disableAnimations ? null : _sway;
    final appLocalizations = context.appLocalizations;

    final revealPadding = EdgeInsets.only(
      top: widget.padding.top,
      bottom: widget.padding.bottom,
    );

    Widget spaced(Widget child) => Padding(
      padding: EdgeInsets.only(bottom: widget.gap),
      child: child,
    );

    return BackLayerScope(
      onBack: widget.onDone,
      child: SliverPadding(
        padding: widget.padding,
        sliver: SliverMainAxisGroup(
          slivers: [
            SliverReorderableList(
              itemCount: cards.length,
              itemBuilder: (_, index) {
                final card = cards[index];
                return DashboardCardPresence(
                  key: ValueKey(card),
                  entering: _entering.contains(card),
                  leaving: _leaving.contains(card),
                  revealPadding: revealPadding,
                  onSettled: () => _settle(card),
                  child: spaced(
                    _EditableCard(
                      item: card,
                      cardKey: widget.cardKeyOf(card),
                      index: index,
                      sway: sway,
                      onRemove: card.removable ? () => _remove(card) : null,
                    ),
                  ),
                );
              },
              // The held card rides in the overlay, outside the density scope,
              // and takes its key along while the list leaves its place empty.
              proxyDecorator: (_, index, animation) => DashboardDensityScope(
                density: DashboardDensity.mobile,
                scale: scale,
                child: spaced(
                  DashboardLiftedCard(
                    animation: animation,
                    child: AbsorbPointer(
                      child: RepaintBoundary(
                        key: widget.cardKeyOf(cards[index]),
                        child: cards[index].card,
                      ),
                    ),
                  ),
                ),
              ),
              onReorderItem: _reorder,
            ),
            if (addable.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.only(top: _addableTop),
                sliver: SliverList.list(
                  children: [
                    DashboardSectionLabel(
                      appLocalizations.dashboardAddableSection,
                    ),
                    for (final card in addable)
                      Padding(
                        padding: const EdgeInsets.only(bottom: _rowGap),
                        child: DashboardAddRow(
                          item: card,
                          onAdd: () => _add(card),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Brings an added card in once its room has opened and scrolled into view,
/// and takes a removed one out before closing its room, so the cards around
/// it slide instead of jumping.
class DashboardCardPresence extends StatefulWidget {
  const DashboardCardPresence({
    super.key,
    required this.entering,
    required this.leaving,
    required this.revealPadding,
    required this.onSettled,
    required this.child,
  });

  final bool entering;
  final bool leaving;

  /// What floats over the viewport's edges, kept clear of an opening room.
  final EdgeInsets revealPadding;
  final VoidCallback onSettled;
  final Widget child;

  @override
  State<DashboardCardPresence> createState() => _DashboardCardPresenceState();
}

class _DashboardCardPresenceState extends State<DashboardCardPresence>
    with SingleTickerProviderStateMixin {
  final _content = GlobalKey();
  late final _controller = AnimationController(
    vsync: this,
    value: widget.entering ? 0 : 1,
  );
  late final _roomShare =
      dashboardMoveDuration.inMicroseconds /
      (dashboardMoveDuration + _appearDuration).inMicroseconds;
  late final _room = CurvedAnimation(
    parent: _controller,
    curve: Interval(0, _roomShare, curve: Curves.easeOutCubic),
    reverseCurve: Interval(0, _roomShare, curve: Curves.easeInCubic),
  );
  late final _appear = CurvedAnimation(
    parent: _controller,
    curve: Interval(_roomShare, 1, curve: Curves.easeOutCubic),
  );
  VoidCallback? _follow;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.duration = context.motionDuration(
      dashboardMoveDuration + _appearDuration,
    );
    if (widget.entering && _controller.isDismissed) {
      _run();
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
  }

  @override
  void didUpdateWidget(DashboardCardPresence oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.leaving != oldWidget.leaving) {
      _run();
    }
  }

  @override
  void dispose() {
    _stopFollowing();
    _room.dispose();
    _appear.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _run() {
    final run = widget.leaving ? _controller.reverse() : _controller.forward();
    run.then((_) {
      if (mounted) {
        widget.onSettled();
      }
    });
  }

  void _reveal() {
    final box = _content.currentContext?.findRenderObject();
    final position = Scrollable.maybeOf(context)?.position;
    if (!mounted || box is! RenderBox || !box.hasSize || position == null) {
      return;
    }
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport == null) {
      return;
    }
    final rect = widget.revealPadding.inflateRect(Offset.zero & box.size);
    final leading = viewport.getOffsetToReveal(box, 0, rect: rect).offset;
    final trailing = viewport.getOffsetToReveal(box, 1, rect: rect).offset;
    final from = position.pixels;
    final to = clampDouble(
      trailing > leading ? leading : clampDouble(from, trailing, leading),
      position.minScrollExtent,
      position.maxScrollExtent + box.size.height * (1 - _room.value),
    );
    if ((to - from).abs() < precisionErrorTolerance) {
      return;
    }
    // Moved once each frame has laid the grown room out: a jump past the old
    // scroll end would send the position bouncing back to it.
    void follow() {
      final room = _room.value;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && position.hasPixels) {
          position.jumpTo(lerpDouble(from, to, room)!);
        }
      });
      if (room == 1) {
        _stopFollowing();
      }
    }

    _follow = follow;
    _room.addListener(follow);
  }

  void _stopFollowing() {
    final follow = _follow;
    if (follow != null) {
      _room.removeListener(follow);
      _follow = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: widget.leaving,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, child) => Align(
          alignment: AlignmentDirectional.topStart,
          heightFactor: _room.value,
          child: KeyedSubtree(
            key: _content,
            child: Opacity(
              opacity: _appear.value,
              child: Transform.scale(
                scale: lerpDouble(_appearScale, 1, _appear.value)!,
                child: child,
              ),
            ),
          ),
        ),
        child: widget.child,
      ),
    );
  }
}

class _EditableCard extends StatelessWidget {
  const _EditableCard({
    required this.item,
    required this.cardKey,
    required this.index,
    required this.sway,
    required this.onRemove,
  });

  final DashboardWidget item;
  final GlobalKey cardKey;
  final int index;
  final Animation<double>? sway;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final card = AbsorbPointer(
      child: RepaintBoundary(key: cardKey, child: item.card),
    );
    final onRemove = this.onRemove;
    final content = Stack(
      fit: StackFit.passthrough,
      children: [
        ReorderDragStartListener(index: index, child: card),
        if (onRemove != null)
          PositionedDirectional(
            top: 0,
            end: 0,
            child: DashboardRemoveButton(item: item, onPressed: onRemove),
          ),
      ],
    );
    final sway = this.sway;
    // The sway repaints every frame; the boundary keeps that to this card.
    return RepaintBoundary(
      child: sway == null
          ? content
          : DashboardCardSway(sway: sway, seed: item.index, child: content),
    );
  }
}

class DashboardCardSway extends AnimatedWidget {
  const DashboardCardSway({
    super.key,
    required Animation<double> sway,
    required this.seed,
    required this.child,
  }) : super(listenable: sway);

  final int seed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (identical(listenable, kAlwaysDismissedAnimation)) return child;
    final swings = _swaysPerLoop[seed % _swaysPerLoop.length];
    final turn =
        (listenable as Animation<double>).value * 2 * math.pi * swings +
        seed * _swayPhaseStep;
    return Transform.translate(
      offset: Offset(0, math.cos(turn) * _swayBob),
      child: Transform.rotate(angle: math.sin(turn) * _swayTurn, child: child),
    );
  }
}

class DashboardLiftedCard extends StatelessWidget {
  const DashboardLiftedCard({
    super.key,
    required this.animation,
    required this.child,
  });

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final shadows = DashboardShadows.e2(context);
    final shape = AppShape.all(
      DashboardDensityScope.of(context).isDesktop
          ? DashboardCorner.desktopCard
          : DashboardCorner.mobileCard,
    );
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final t = Curves.easeOut.transform(animation.value);
        return Transform.scale(
          scale: 1 + _liftGrowth * t,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              shape: shape,
              shadows: [
                for (final shadow in shadows)
                  shadow.copyWith(
                    color: shadow.color.withValues(alpha: shadow.color.a * t),
                  ),
              ],
            ),
            child: child,
          ),
        );
      },
      child: Surface.transparent(child: child),
    );
  }
}

class DashboardSectionLabel extends StatelessWidget {
  const DashboardSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
      child: Text(
        text,
        style: AppTextStyle.footnote
            .of(context, emphasized: true)
            .copyWith(color: context.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

class DashboardAddRow extends StatelessWidget {
  const DashboardAddRow({super.key, required this.item, required this.onAdd});

  final DashboardWidget item;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final colors = DashboardColors.of(context);
    final label = item.label(context);
    final description = item.description(context);
    return Container(
      height: _rowHeight,
      padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 8, 0),
      decoration: ShapeDecoration(
        color: colors.card.withValues(alpha: 0.55),
        shape: AppShape.all(DashboardCorner.mobileBlock),
      ),
      child: Row(
        spacing: 12,
        children: [
          _RoundButton(
            glyph: AppGlyphs.add,
            tooltip: '${context.appLocalizations.add} $label',
            background: colorScheme.primary,
            foreground: colorScheme.onPrimary,
            onPressed: onAdd,
          ),
          Container(
            width: 40,
            height: 40,
            decoration: ShapeDecoration(
              color: colors.card,
              shape: AppShape.all(DashboardCorner.badge),
            ),
            child: Center(
              child: GlyphIcon(
                item.glyph,
                size: 20,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.subheadline.of(context, emphasized: true),
                ),
                if (description != null)
                  Text(
                    description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DashboardText.label(context),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class DashboardRemoveButton extends StatelessWidget {
  const DashboardRemoveButton({
    super.key,
    required this.item,
    required this.onPressed,
  });
  final DashboardWidget item;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => _RoundButton(
    glyph: AppGlyphs.remove,
    tooltip: '${context.appLocalizations.remove} ${item.label(context)}',
    background: context.colorScheme.errorContainer,
    foreground: context.colorScheme.onErrorContainer,
    onPressed: onPressed,
  );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.glyph,
    required this.tooltip,
    required this.background,
    required this.foreground,
    required this.onPressed,
  });

  final Glyph glyph;
  final String tooltip;
  final Color background;
  final Color foreground;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 28,
      child: IconButton(
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        style: ButtonStyle.from(
          backgroundColor: background,
          foregroundColor: foreground,
          minimumSize: const Size.square(28),
          fixedSize: const Size.square(28),
          tapTargetSize: TapTargetSize.shrinkWrap,
        ),
        onPressed: onPressed,
        icon: GlyphIcon(glyph, size: 16, color: foreground),
      ),
    );
  }
}
