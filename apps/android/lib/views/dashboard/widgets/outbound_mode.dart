import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:fl_clash/views/config/rules.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/views/profiles/warp_routing.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart';

import 'card.dart';

Glyph _glyphOf(Mode mode) => switch (mode) {
  Mode.rule => AppGlyphs.rules,
  Mode.global => AppGlyphs.proxies,
  Mode.direct => AppGlyphs.target,
};

void _changeMode(WidgetRef ref, Mode mode) {
  if (ref.read(patchClashConfigProvider).mode == mode) return;
  ref.read(setupActionProvider.notifier).changeMode(mode);
}

class _ModeButton extends ConsumerWidget {
  const _ModeButton(
    this.item, {
    required this.selected,
    required this.outer,
    this.stacked = false,
  });
  final Mode item;
  final bool selected;
  final double outer;
  final bool stacked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final labels = context.appLocalizations;
    final style = (stacked ? AppTextStyle.footnote : AppTextStyle.subheadline)
        .of(context, emphasized: true);
    Widget button([VoidCallback? open]) => ConnectedButton(
      selected: selected,
      first: item == Mode.values.first,
      last: item == Mode.values.last,
      outer: outer,
      inner: stacked ? 12 : 10,
      background: DashboardColors.of(context).tone,
      semanticLabel: item.label,
      onTap: open ?? () => _changeMode(ref, item),
      builder: (color) {
        final icon = GlyphIcon(_glyphOf(item), size: 18, color: color);
        final label = Text(
          item.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style.copyWith(color: color),
        );
        final row = Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 6,
          children: [
            if (!stacked) icon,
            Flexible(child: label),
            if (open != null)
              GlyphIcon(AppGlyphs.chevronDown, size: 12, color: color),
          ],
        );
        return stacked
            ? SizedBox(
                height: 52,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 2,
                  children: [icon, row],
                ),
              )
            : row;
      },
    );
    if (!selected ||
        item != Mode.rule ||
        !DashboardDensityScope.desktopControlsOf(context)) {
      return button();
    }
    return PopupAnchor(
      placement: PopupPlacement.overAnchorStart,
      targetBuilder: button,
      popupBuilder: (_) => PopupMenu(
        items: [
          PopupMenuItem(
            label: labels.warpRouting,
            subtitle: '${labels.warpCampus} · ${labels.warpBlocking}',
            glyph: AppGlyphs.split,
            onPressed: () => showNestedSheet<void>(
              context,
              builder: (_) => const WarpRoutingPage(),
            ),
          ),
          PopupMenuItem(
            label: labels.addedRules,
            glyph: AppGlyphs.rules,
            onPressed: () => showNestedSheet<void>(
              context,
              builder: (_) => const AddedRulesView(),
            ),
          ),
        ],
      ),
    );
  }
}

class OutboundModeCard extends ConsumerWidget {
  const OutboundModeCard({super.key});

  static const _outer = 26.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(
      patchClashConfigProvider.select((state) => state.mode),
    );
    return DashboardCard(
      semanticLabel: context.appLocalizations.outboundMode,
      child: Column(
        children: [
          DashboardCardHeader(
            glyph: AppGlyphs.split,
            title: context.appLocalizations.outbound,
          ),
          const SizedBox(height: 12),
          ConnectedButtonGroup(
            children: [
              for (final item in Mode.values)
                Expanded(
                  child: _ModeButton(
                    item,
                    selected: item == mode,
                    outer: _outer,
                    stacked: true,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The desktop control row's mode switch; its buttons sit as far in from the
/// card's ends as from its edges so their corners stay concentric.
class OutboundModeBar extends ConsumerWidget {
  const OutboundModeBar({super.key});

  static const _inset = 8.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final density = DashboardDensityScope.of(context);
    final mode = ref.watch(
      patchClashConfigProvider.select((state) => state.mode),
    );
    final appLocalizations = context.appLocalizations;
    final outer = dashboardCardRadius(density) - _inset;
    return DashboardCard(
      semanticLabel: appLocalizations.outboundMode,
      padding: EdgeInsetsDirectional.fromSTEB(
        dashboardCardPadding(density).left,
        _inset,
        _inset,
        _inset,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          spacing: 16,
          children: [
            GlyphIcon(
              AppGlyphs.split,
              size: 18,
              color: context.colorScheme.onSurfaceVariant,
            ),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth / 4),
              child: Text(
                appLocalizations.outbound,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DashboardText.cardTitle(context),
              ),
            ),
            Expanded(
              child: ConnectedButtonGroup(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final item in Mode.values)
                    Expanded(
                      child: _ModeButton(
                        item,
                        selected: item == mode,
                        outer: outer,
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
