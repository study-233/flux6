import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:dio/dio.dart';
import 'package:fl_clash/common/exception.dart';
import 'package:fl_clash/common/release_asset.dart';

const updatePublicKey = 'HjIE2zuPCS/3+prhzZNhvfpSomLfSWCUKJV4Q1r0Cnk=';

Future<String> verifiedReleaseDigest(
  Stream<Uint8List> body, {
  required String tag,
  required String name,
  required String publicKey,
}) async {
  final rejected = ReleaseNotVerifiedException(name);
  final bytes = BytesBuilder(copy: false);
  await for (final chunk in body) {
    if (bytes.length + chunk.length > 32768) throw rejected;
    bytes.add(chunk);
  }
  try {
    final envelope = jsonDecode(utf8.decode(bytes.takeBytes()));
    if (envelope case {
      'manifest': final String text,
      'signature': final String signature,
    }) {
      // Bind the publisher's signature to this format and the exact Git tag,
      // including any rebuild suffix folded into the release file names.
      final header = 'Flux6 update v1\n$tag\n';
      final raw = base64Decode(signature);
      if (!text.startsWith(header) || raw.length != 64) throw rejected;
      final key = SimplePublicKey(
        base64Decode(publicKey),
        type: KeyPairType.ed25519,
      );
      if (!await Ed25519().verify(
        utf8.encode(text),
        signature: Signature(raw, publicKey: key),
      )) {
        throw rejected;
      }
      return releaseChecksum(text.substring(header.length), name) ??
          (throw ReleaseFileMissingException(name));
    }
  } on FormatException {
    throw rejected;
  }
  throw rejected;
}

/// dart:io otherwise follows redirects before the caller sees Location.
final class ReleaseAdapter implements HttpClientAdapter {
  ReleaseAdapter(this.inner);

  final HttpClientAdapter inner;
  static const _hosts = {
    'api.github.com',
    'github.com',
    'release-assets.githubusercontent.com',
    'objects.githubusercontent.com',
    'github-releases.githubusercontent.com',
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    var uri = options.uri;
    for (var hops = 0; hops <= 5; hops++) {
      if (uri.scheme != 'https' ||
          uri.userInfo.isNotEmpty ||
          uri.port != 443 ||
          !_hosts.contains(uri.host)) {
        break;
      }
      final response = await inner.fetch(
        options.copyWith(
          path: uri.toString(),
          queryParameters: const {},
          followRedirects: false,
        ),
        requestStream,
        cancelFuture,
      );
      if (!options.followRedirects ||
          !const {301, 302, 303, 307, 308}.contains(response.statusCode)) {
        return response;
      }
      await response.stream.listen(null).cancel();
      final locations = response.headers[HttpHeaders.locationHeader];
      if (locations == null ||
          locations.length != 1 ||
          locations.single.isEmpty) {
        break;
      }
      uri = uri.resolve(locations.single);
    }
    throw DioException(
      requestOptions: options,
      message: 'Blocked update redirect',
    );
  }

  @override
  void close({bool force = false}) => inner.close(force: force);
}
