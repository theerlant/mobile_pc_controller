import 'dart:io';

/// A desktop discovered passively via `BroadcastPacket`.
final class DiscoveredPeer {
  const DiscoveredPeer({
    required this.deviceId,
    required this.deviceName,
    required this.address,
    required this.port,
    required this.lastSeen,
  });

  final int deviceId;
  final String deviceName;
  final InternetAddress address;
  final int port;
  final DateTime lastSeen;

  Duration age(DateTime now) => now.difference(lastSeen);

  DiscoveredPeer copyWith({
    String? deviceName,
    InternetAddress? address,
    int? port,
    DateTime? lastSeen,
  }) {
    return DiscoveredPeer(
      deviceId: deviceId,
      deviceName: deviceName ?? this.deviceName,
      address: address ?? this.address,
      port: port ?? this.port,
      lastSeen: lastSeen ?? this.lastSeen,
    );
  }
}
