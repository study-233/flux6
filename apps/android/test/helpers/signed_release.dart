import 'dart:convert';

import 'package:cryptography/cryptography.dart';

final class TestPublisher {
  final SimpleKeyPair _key;
  final String publicKey;

  TestPublisher._(this._key, this.publicKey);

  static Future<TestPublisher> create() async {
    final key = await Ed25519().newKeyPair();
    return TestPublisher._(
      key,
      base64Encode((await key.extractPublicKey()).bytes),
    );
  }

  Future<String> sign(String tag, String sums) async {
    final manifest = 'Flux6 update v1\n$tag\n$sums';
    final signature = await Ed25519().sign(
      utf8.encode(manifest),
      keyPair: _key,
    );
    return jsonEncode({
      'manifest': manifest,
      'signature': base64Encode(signature.bytes),
    });
  }
}
