import 'dart:convert';
import 'dart:typed_data';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/freev6.dart';
import 'package:fl_clash/common/warp_routing.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _WarpSourceChanged implements Exception {}

enum WarpSetupStatus {
  idle,
  preparing,
  ready,
  storageFailed,
  registrationFailed,
  profileFailed,
}

enum WarpSaveResult { applied, saved, applyFailed, conflict, failed }

final warpSetupProvider = NotifierProvider<WarpSetup, WarpSetupStatus>(
  WarpSetup.new,
);

final usesWarpProvider = FutureProvider.autoDispose<bool>((ref) async {
  final profile = ref.watch(currentProfileProvider);
  if (profile == null) return false;
  if (profile.overrides.warpProfileId != null) return true;
  final prefs = await SharedPreferences.getInstance();
  return prefs.getInt('flux6.warp.profile') == profile.id;
}, retry: (_, _) => null);

class WarpSetup extends Notifier<WarpSetupStatus> {
  late final _core = ref.read(coreHandlerProvider);
  late final _preparation = FreeV6Preparation(_core, const FreeV6Storage());

  @override
  WarpSetupStatus build() => WarpSetupStatus.idle;

  Future<({WarpRouting policy, List<String> builtins})> readRouting() async {
    final prefs = await SharedPreferences.getInstance();
    final source = await readWarpSource(prefs.getInt('flux6.warp.profile'));
    final rules = await const WarpRouting(campus: []).rules(_core);
    return (
      policy: WarpRouting.fromProfile(source?.document),
      builtins: [for (final rule in rules) rule.split(',')[1]],
    );
  }

  Future<int> ensureWarpProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getInt('flux6.warp.profile');
    if (id != null &&
        ref.read(profilesProvider).getProfile(id) != null &&
        await readWarpSource(id) != null) {
      return id;
    }
    final result = await prepare(routing: const WarpRouting());
    if (result != WarpSaveResult.saved && result != WarpSaveResult.applied) {
      throw MessageException(currentAppLocalizations.warpSetupFailed);
    }
    return prefs.getInt('flux6.warp.profile')!;
  }

  Future<Map<String, Object?>> _buildDocument({
    required Profile profile,
    required Map<String, Object?>? existing,
    required WarpRouting policy,
    required WarpRouting previous,
    required bool regenerate,
    required void Function(WarpPreparationStep) onStep,
  }) async {
    final newRules = await policy.rules(_core);
    final oldRules = await previous.renderedPolicy(existing).rules(_core);
    late Map<String, Object?> source;
    if (existing != null && !regenerate) {
      source = existing;
    } else {
      final generated =
          jsonDecode(await _preparation.prepare(const [], onStep: onStep))
              as Map<String, Object?>;
      source = existing == null
          ? generated
          : refreshWarpNodes(existing, generated);
    }
    final providers = source['rule-providers'];
    if (existing != null &&
        profile.scriptId == null &&
        providers is Map &&
        providers.containsKey('rule00')) {
      final (local, global) = await (
        ref.read(profileRulesProvider(profile.id).future),
        ref.read(globalRulesProvider.future),
      ).wait;
      final overrides = ref.read(profileOverridesProvider(profile.id));
      if (overrides.ruleSets.isEmpty &&
          [...local, ...global].every((rule) => rule.ruleSets.isEmpty)) {
        await compactLegacyWarpRules(source, oldRules, _core);
      }
    }
    return withWarpRouting(source, policy, oldRules, newRules);
  }

  Future<WarpSaveResult> prepare({
    bool automatic = false,
    WarpRouting? routing,
    WarpRouting? expected,
  }) async {
    if (state == WarpSetupStatus.preparing) return WarpSaveResult.failed;
    state = WarpSetupStatus.preparing;
    var stage = WarpPreparationStep.storage;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (automatic && prefs.getBool('flux6.warp.complete') == true) {
        state = WarpSetupStatus.idle;
        return WarpSaveResult.saved;
      }
      final storedId = prefs.getInt('flux6.warp.profile');
      final profile =
          ref.read(profilesProvider).getProfile(storedId) ??
          Profile.normal(label: 'Flux6 WARP');
      final id = storedId ?? profile.id;
      final snapshot = await readWarpSource(storedId);
      final existing = snapshot?.document;
      stage = WarpPreparationStep.profile;
      final previous = WarpRouting.fromProfile(existing);
      if (expected != null && !previous.sameAs(expected)) {
        state = WarpSetupStatus.idle;
        return WarpSaveResult.conflict;
      }
      final policy = routing ?? previous;
      final document = await _buildDocument(
        profile: profile.copyWith(id: id),
        existing: existing,
        policy: policy,
        previous: previous,
        regenerate: routing == null,
        onStep: (next) => stage = next,
      );
      final bytes = Uint8List.fromList(
        utf8.encode(await encodeYamlTask(document)),
      );
      if (storedId == null && !await prefs.setInt('flux6.warp.profile', id)) {
        throw StateError('profile id');
      }
      final sourcePath = await appPath.getProfilePath(id.toString());
      final prepared = await profile
          .copyWith(id: id, autoUpdate: false)
          .saveFile(
            bytes,
            validate: (path, _) async {
              final issue = await _core.validateConfig(path);
              if (issue == null &&
                  await readTextFileTask(sourcePath) != snapshot?.text) {
                throw _WarpSourceChanged();
              }
              return issue;
            },
          );
      final latest = ref.read(profilesProvider).getProfile(id);
      await ref
          .read(profilesProvider.notifier)
          .putAndWait(
            latest?.copyWith(lastUpdateDate: prepared.lastUpdateDate) ??
                prepared,
          );
      // Editing an inactive WARP profile must not switch away from a subscription.
      final select =
          routing == null ||
          (existing == null && ref.read(currentProfileIdProvider) == null);
      if (select) {
        if (system.isAndroid) {
          ref
              .read(vpnSettingProvider.notifier)
              .update((value) => value.copyWith(ipv6: true));
        }
        ref.read(currentProfileIdProvider.notifier).value = id;
      }
      final active =
          ref.read(currentProfileIdProvider) == id ||
          ref.read(currentProfileProvider)?.overrides.warpProfileId == id;
      if (active &&
          !await ref
              .read(setupActionProvider.notifier)
              .applyProfile(force: true)) {
        state = WarpSetupStatus.profileFailed;
        return WarpSaveResult.applyFailed;
      }
      if (!await preferences.saveConfig(ref.read(configProvider)) ||
          !await prefs.setBool('flux6.warp.complete', true)) {
        throw StateError('profile not saved');
      }
      state = WarpSetupStatus.ready;
      return active ? WarpSaveResult.applied : WarpSaveResult.saved;
    } on _WarpSourceChanged {
      state = WarpSetupStatus.idle;
      return WarpSaveResult.conflict;
    } catch (_) {
      state = switch (stage) {
        WarpPreparationStep.storage => WarpSetupStatus.storageFailed,
        WarpPreparationStep.registration => WarpSetupStatus.registrationFailed,
        WarpPreparationStep.profile => WarpSetupStatus.profileFailed,
      };
      return WarpSaveResult.failed;
    }
  }
}
