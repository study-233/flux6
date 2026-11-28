import 'dart:io';

enum WarpIpv6Status { noAddress, unreachable, reachable, unknown }

Future<bool> _hasAddress() async {
  final interfaces = await NetworkInterface.list(
    type: InternetAddressType.IPv6,
  );
  return interfaces.expand((item) => item.addresses).any((address) {
    if (address.type != InternetAddressType.IPv6) return false;
    final first = address.rawAddress.first;
    // A ULA can have an IPv6 exit via NAT66.
    return (first & 0xe0) == 0x20 || (first & 0xfe) == 0xfc;
  });
}

Future<bool> _canConnect(String address) async {
  try {
    final socket = await Socket.connect(
      InternetAddress(address),
      443,
      timeout: const Duration(seconds: 3),
    );
    socket.destroy();
    return true;
  } on SocketException {
    return false;
  }
}

Future<WarpIpv6Status> diagnoseWarpIpv6({
  Future<bool> Function() hasAddress = _hasAddress,
  Future<bool> Function(String) canConnect = _canConnect,
}) async {
  try {
    // Try the OS route even if interface enumeration is restricted.
    final reached = await Future.wait([
      canConnect('2606:4700:103::1'),
      canConnect('2606:4700:104::1'),
    ]);
    if (reached.contains(true)) return WarpIpv6Status.reachable;
    return await hasAddress()
        ? WarpIpv6Status.unreachable
        : WarpIpv6Status.noAddress;
  } on Exception {
    return WarpIpv6Status.unknown;
  }
}
