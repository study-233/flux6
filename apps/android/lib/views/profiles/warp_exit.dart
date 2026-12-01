import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/features/form/form.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> showWarpExitForm(BuildContext context, WidgetRef ref) async {
  final labels = context.appLocalizations;
  final action = ref.read(profilesActionProvider.notifier);
  final item = await showNamedUrlForm(
    context,
    title: labels.catalogAdd,
    urlLabel: labels.warpExitLink,
    urlValidator: (value) {
      final link = value?.trim() ?? '';
      return link.isShareLink || link.isUrl ? null : labels.invalidLinkTip;
    },
  );
  if (item == null) return;
  await action.addWarpExit(item.url, label: item.label);
}
