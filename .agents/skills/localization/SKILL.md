---
name: localization
description: Use when changing Flux6 user-facing text or translations, scanning hardcoded UI strings, updating Android ARB files, or repairing generated locale output.
license: GPL-3.0; see ../../LICENSE and ../../UPSTREAM.md
---

# Localization

Read [AGENTS.md](../../../AGENTS.md) and the target platform's instructions. Paths below are repository-relative.
Use the existing text mechanism of the affected client; a copy edit is not permission to introduce a translation
framework across all clients. README translation is ordinary documentation work.

## Shared Flutter UI

Read [Android rules](../../../apps/android/.agents/rules.md) for ARB accessors and dynamic message keys, and
[commands](../../../apps/android/.agents/commands.md) for environment preparation. Run these commands from `apps/android/`.

1. Scan the relevant UI sources and inspect nearby keys before adding one:

   ```bash
   rg -n '[\p{Han}]' lib -g '!l10n/**' -g '!**/generated/**'
   ```

2. Update the source files in `apps/android/arb/`. The existing locales are `en`, `zh`, `ja`, `ru`, `fr`, `es` and
   `ko`; confirm the directory when adding a key so every supported locale and placeholder contract stays consistent.
   Preserve ARB metadata, interpolation names and plural semantics. Do not silently label untranslated text as translated.
3. In widgets use `context.appLocalizations` from `lib/common/context.dart`; outside widgets use
   `currentAppLocalizations` from `lib/common/app_localizations.dart`. Reuse the static enum-label switches in
   `lib/common/l10n_labels.dart` instead of composing `Intl.message` keys at runtime.
4. Regenerate and verify:

   ```bash
   flutter gen-l10n
   flutter analyze --no-fatal-infos
   flutter test test/l10n test/lint/dynamic_message_key_test.dart
   ```

5. Inspect the generated diff and repeat the targeted text scan. Fix missing or fallback values in ARB and regenerate;
   never manually patch `lib/l10n/`. Add affected widget checks if the text changes layout or interaction.

## Native messages

The desktop runners use the same ARB localization for Flutter screens. Check platform-specific strings in
the native runner separately. Preserve service protocol keys and errors. Keep the historical Web client separate.
