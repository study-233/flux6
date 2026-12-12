import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart' show Ed25519, SimpleKeyPair;
import 'package:fl_clash/common/release_asset.dart';
import 'package:fl_clash/common/release_manifest.dart';
import 'package:fl_clash/common/release_version.dart';
import 'package:path/path.dart' as p;

Future<String> signRelease(
  String tag,
  List<File> files,
  SimpleKeyPair key, {
  String publicKey = updatePublicKey,
}) async {
  if (base64Encode((await key.extractPublicKey()).bytes) != publicKey) {
    throw StateError('The signing key does not match the Flux6 update key');
  }
  if (files.isEmpty ||
      !tag.startsWith('v') ||
      ReleaseVersion.tryParse(tag) == null ||
      !namesReleaseFiles(tag)) {
    throw const FormatException(
      'Expected a version tag and at least one installer',
    );
  }
  final available = {
    for (final abi in [Abi.androidArm64, Abi.macosArm64, Abi.windowsX64])
      updateAssetName(tag, selfUpdateAssetFor(abi, replaceable: true)!),
  };
  final manifest = StringBuffer('Flux6 update v1\n$tag\n');
  for (final file in files) {
    final name = p.basename(file.path);
    if (!available.remove(name) || await file.length() == 0) {
      throw FormatException(
        'Unexpected, empty or duplicate installer for $tag',
      );
    }
    final digest = await sha256.bind(file.openRead()).first;
    manifest.writeln('$digest  $name');
  }
  final text = manifest.toString();
  final signature = await Ed25519().sign(utf8.encode(text), keyPair: key);
  return jsonEncode({
    'manifest': text,
    'signature': base64Encode(signature.bytes),
  });
}

Future<void> main(List<String> args) async {
  if (args.length < 2 || stdin.hasTerminal) {
    stderr.writeln(
      'Usage: dart tool/sign_release.dart vX.Y.Z installer... < key-file',
    );
    exitCode = 2;
    return;
  }
  final tag = args.first;
  final files = args.skip(1).map(File.new).toList();
  // Never include a decoder exception with its source in release logs.
  late SimpleKeyPair key;
  try {
    final seed = base64Decode(stdin.readLineSync()?.trim() ?? '');
    if (seed.length != 32) throw const FormatException();
    key = await Ed25519().newKeyPairFromSeed(seed);
  } on FormatException {
    stderr.writeln('Expected a Base64-encoded Ed25519 seed on stdin');
    exitCode = 2;
    return;
  }
  final signed = await signRelease(tag, files, key);
  final output = File(p.join(files.first.parent.path, updateManifestName(tag)));
  await output.create(exclusive: true);
  await output.writeAsString('$signed\n', flush: true);
  stdout.writeln(output.path);
}
