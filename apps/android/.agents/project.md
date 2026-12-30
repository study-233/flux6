# Flux6 shared Flutter client

Android, macOS and Windows build this project. See [sources and tests](../FREEV6.md)
and [commands](commands.md). The platform runners, desktop lifecycle and build hooks ship with this tree.
Use the root workflows for release builds. Source pins and local adaptations live alongside the component.

## Dependencies

The `yaml_writer` fork (`chen08209/yaml_writer`) was replaced by
`lib/common/yaml_writer.dart`. Its key quoting let keys such as `!a`, `'a` or
`0x1F` reach the Core's yaml.v3 as a parse error or a non-string; a merge key
`<<` stays plain on purpose, because `package:yaml` keeps it as an ordinary key
and the Core applies the merge.

The `code_forge` fork (`chen08209/code_forge`) is frozen: its Dart code now lives
in the in-repo `plugins/code_forge` package and its Rust code in the `editor/`
module of `plugins/rust_api`, both trimmed to what FlClash uses.
`plugins/code_forge/README.md` records what was kept and what was removed;
upstream's MIT notice stays in `plugins/code_forge/LICENSE`.

## Development tools

Use the SDK selected by `scripts/android/env.sh` and the checked-in lockfile.
Analyzer 14.3.0 supports Dart 3.14. Analyzer 14.8.0 breaks build_runner 2.16.1
at `AnalysisOptionsImpl.contextFeatures`. Test upgrades with generation, analysis and the full suite.
See [Flutter upgrade notes](flutter-upgrade.md) for platform regression cases.

`_initDynamicColor` in `lib/bootstrap.dart` takes the system's seeds and accent color from `DynamicColorPlugin`,
in the plugin at `plugins/dynamic_color`, which keeps the native side out of the UI library's
own tree. Everything downstream sees `DynamicColorSeeds`.
