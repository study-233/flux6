import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/warp_ipv6.dart';
import 'package:fl_clash/common/warp_routing.dart';
import 'package:fl_clash/common/warp_setup.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/form/form.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class WarpRoutingPage extends ConsumerStatefulWidget {
  const WarpRoutingPage({super.key});
  @override
  ConsumerState<WarpRoutingPage> createState() => _WarpRoutingPageState();
}

class _WarpRoutingPageState extends ConsumerState<WarpRoutingPage> {
  WarpRouting? _policy;
  WarpRouting? _baseline;
  List<String> _builtins = [];
  WarpSaveResult? _result;
  bool _loadFailed = false;
  WarpIpv6Status? _probe;
  bool _checking = false;
  static final _domain = RegExp(
    r'^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$',
    caseSensitive: false,
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await ref.read(warpSetupProvider.notifier).readRouting();
      if (!mounted) return;
      setState(() {
        _policy = _baseline = data.policy;
        _result = null;
        _builtins = data.builtins;
        _loadFailed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<bool> _save() async {
    final result = await ref
        .read(warpSetupProvider.notifier)
        .prepare(routing: _policy!, expected: _baseline);
    final stored =
        result == WarpSaveResult.applied || result == WarpSaveResult.saved;
    if (mounted) {
      setState(() {
        _result = result;
        if (stored || result == WarpSaveResult.applyFailed) _baseline = _policy;
      });
    }
    return stored;
  }

  void _change(WarpRouting policy) => setState(() {
    _policy = policy;
    _result = null;
  });

  Future<void> _diagnose() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _probe = null;
    });
    final result = await diagnoseWarpIpv6();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _probe = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final policy = _policy;
    final busy = ref.watch(warpSetupProvider) == WarpSetupStatus.preparing;
    Widget editor(bool campus, List<String> entries) {
      final title = campus ? l.warpCampus : l.warpBlocklist;
      return ListItem.open(
        title: Text(title),
        subtitle: Text(l.itemsCount(entries.length)),
        widget: ListEditView(
          title: title,
          items: entries,
          titleBuilder: (entry) => Text(entry),
          itemMaxLength: 253,
          itemValidator: (entry) {
            if (entry.length <= 253 &&
                    _domain.hasMatch(entry) &&
                    InternetAddress.tryParse(entry) == null ||
                campus && isCidr(entry)) {
              return null;
            }
            return campus ? l.warpCampusHint : l.warpDomainHint;
          },
        ),
        onChanged: (value) {
          if (value is! List || policy == null) return;
          final list = List<String>.from(value);
          _change(
            WarpRouting(
              campus: campus ? list : policy.campus,
              domains: campus ? policy.domains : list,
              mode: policy.mode,
            ),
          );
        },
      );
    }

    final probeText = _checking
        ? l.loading
        : switch (_probe) {
            WarpIpv6Status.reachable => l.warpIpv6Reached,
            WarpIpv6Status.unreachable => l.warpIpv6Unreachable,
            WarpIpv6Status.noAddress => l.warpIpv6NoAddress,
            WarpIpv6Status.unknown => l.warpIpv6Unknown,
            null => null,
          };
    final diagnostic = generateSection(
      footer: ref.watch(isStartProvider) || _probe == WarpIpv6Status.noAddress
          ? l.warpIpv6Guide
          : null,
      items: [
        ListItem(
          title: Text(l.warpIpv6Check),
          onTap: _checking ? null : _diagnose,
          subtitle: probeText == null ? null : Text(probeText),
        ),
      ],
    );
    if (policy == null) {
      return Scaffold(
        title: l.warpRouting,
        body: ListView(
          children: [
            ListItem(
              title: Text(_loadFailed ? l.retry : l.loading),
              onTap: _loadFailed ? _load : null,
            ),
            diagnostic,
          ],
        ),
      );
    }
    final mode = ref.watch(
      patchClashConfigProvider.select((config) => config.mode),
    );
    return PopGuard(
      onPop: _baseline != null && !policy.sameAs(_baseline!)
          ? (_) async {
              if (busy) return false;
              final save = await dialogs.showSaveChanges();
              if (!mounted || save == null) return false;
              return !save || await _save();
            }
          : null,
      child: FormPage(
        title: l.warpRouting,
        saving: busy,
        onSave: _save,
        error: switch (_result) {
          WarpSaveResult.failed => l.warpSetupFailed,
          WarpSaveResult.applyFailed => l.warpApplyFailed,
          _ => null,
        },
        children: [
          AbsorbPointer(
            absorbing: busy,
            child: generateSection(
              footer: mode == Mode.rule ? null : l.warpRuleModeHint(mode.label),
              items: [
                editor(true, policy.campus),
                ListItem<WarpBlockMode>.options(
                  title: Text(l.warpBlocking),
                  options: WarpBlockMode.values,
                  value: policy.mode,
                  textBuilder: (mode) => switch (mode) {
                    WarpBlockMode.builtin => l.warpBuiltin,
                    WarpBlockMode.custom => l.custom,
                    WarpBlockMode.off => l.disabled,
                  },
                  onChanged: (mode) => _change(
                    WarpRouting(
                      campus: policy.campus,
                      domains: policy.domains,
                      mode: mode,
                    ),
                  ),
                ),
                if (policy.mode == WarpBlockMode.custom)
                  editor(false, policy.domains),
                if (policy.mode == WarpBlockMode.builtin)
                  ListItem(
                    title: Text(l.warpBlocklist),
                    subtitle: Text(l.itemsCount(_builtins.length)),
                    onTap: () => dialogs.showAlert(
                      title: l.warpBuiltin,
                      message: TextSpan(text: _builtins.join('\n')),
                    ),
                  ),
              ],
            ),
          ),
          if (_result == WarpSaveResult.applied ||
              _result == WarpSaveResult.saved)
            ListItem(
              title: Text(
                _result == WarpSaveResult.applied ? l.applied : l.warpSaved,
              ),
            ),
          if (_result == WarpSaveResult.conflict)
            ListItem(title: Text(l.warpReloadRules), onTap: _load),
          diagnostic,
        ],
      ),
    );
  }
}
