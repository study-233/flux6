import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/campus_usage.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../style.dart';
import 'card.dart';

class CampusUsageCard extends ConsumerWidget {
  const CampusUsageCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final labels = context.appLocalizations;
    final ready = ref.watch(initProvider);
    final state = ready ? ref.watch(campusUsageProvider) : null;
    final loading = state == null || state.isLoading;
    final usage = loading ? null : state.asData?.value;
    final numbers = NumberFormat('#,##0.00', labels.localeName);
    final v4Color = context.colorScheme.primary;
    final v6Color = DashboardColors.of(context).series2;
    final balance = usage?.balanceFen;
    return DashboardCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: 6,
        children: [
          DashboardCardHeader(
            glyph: AppGlyphs.wifi,
            title: labels.ustbUsage,
            trailing: [
              if (!loading)
                DashboardIconButton(
                  glyph: AppGlyphs.refresh,
                  tooltip: labels.ustbRefresh,
                  onPressed: () => ref.invalidate(campusUsageProvider),
                ),
            ],
          ),
          if (usage == null)
            Text(
              loading
                  ? labels.loading
                  : state.hasError
                  ? labels.ustbUnavailable
                  : labels.ustbSignIn,
              style: DashboardText.label(context),
            )
          else ...[
            Column(
              spacing: 4,
              children: [
                _UsageRow('IPv4', numbers.format(usage.ipv4MB), v4Color),
                _UsageRow('IPv6', numbers.format(usage.ipv6MB), v6Color),
              ],
            ),
            if (usage.ipv4MB > 0 || usage.ipv6MB > 0)
              ClipRSuperellipse(
                borderRadius: BorderRadius.circular(3),
                child: SizedBox(
                  height: 5,
                  child: ColoredBox(
                    color: v6Color,
                    child: FractionallySizedBox(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: usage.ipv4MB / (usage.ipv4MB + usage.ipv6MB),
                      child: ColoredBox(color: v4Color),
                    ),
                  ),
                ),
              ),
            if (balance != null)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(labels.ustbBalance, style: DashboardText.label(context)),
                  Flexible(
                    child: Text(
                      '¥${numbers.format(balance / 100)}',
                      style: DashboardText.unit(context, AppTextStyle.footnote),
                    ),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}

class _UsageRow extends StatelessWidget {
  const _UsageRow(this.protocol, this.amount, this.color);
  final String protocol, amount;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 6,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: const SizedBox.square(dimension: 7),
      ),
      Text(protocol, style: DashboardText.label(context)),
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerEnd,
          child: Text.rich(
            TextSpan(
              text: amount,
              style: DashboardText.figure(context, AppTextStyle.title3),
              children: [
                TextSpan(
                  text: ' MB',
                  style: DashboardText.unit(context, AppTextStyle.caption1),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}
