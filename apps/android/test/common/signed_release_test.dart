import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart' show Ed25519, SimpleKeyPair;
import 'package:fl_clash/common/release_manifest.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/sign_release.dart';

void main() {
  late Directory directory;
  late SimpleKeyPair key;
  late String publicKey;
  const tag = 'v0.2.3-beta.2+1';

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('release-signing');
    key = await Ed25519().newKeyPair();
    publicKey = base64Encode((await key.extractPublicKey()).bytes);
  });
  tearDown(() => directory.delete(recursive: true));

  test(
    'the client verifies all three installers signed in one release',
    () async {
      final files = [
        for (final suffix in [
          'android-arm64.apk',
          'macos-arm64.dmg',
          'windows-amd64-setup.exe',
        ])
          await File(
            '${directory.path}/Flux6-0.2.3-beta.2.1-$suffix',
          ).writeAsString(suffix),
      ];
      final signed = await signRelease(tag, files, key, publicKey: publicKey);
      for (final file in files) {
        final digest = await verifiedReleaseDigest(
          Stream.value(utf8.encode(signed)),
          tag: tag,
          name: file.uri.pathSegments.last,
          publicKey: publicKey,
        );
        expect(digest, sha256.convert(await file.readAsBytes()).toString());
      }
    },
  );

  test(
    'refuses the wrong key, mismatched versions and duplicate names',
    () async {
      final apk = await File(
        '${directory.path}/Flux6-0.2.3-beta.2.1-android-arm64.apk',
      ).writeAsString('test');
      await expectLater(signRelease(tag, [apk], key), throwsStateError);
      await expectLater(
        signRelease('v0.2.4', [apk], key, publicKey: publicKey),
        throwsFormatException,
      );
      await expectLater(
        signRelease(tag, [apk, apk], key, publicKey: publicKey),
        throwsFormatException,
      );
    },
  );
}
