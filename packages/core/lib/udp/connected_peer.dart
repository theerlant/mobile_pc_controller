import 'dart:io';

import 'package:core/network_packet/packets/broadcast_packet.dart';

/// Remote peer of an established connection.
///
/// Dumb state holder for one side to own (desktop owns its feeder, mobile
/// owns its client): who the peer is, where to reach it, which session token
/// the pairing established, and the newest accepted data sequence.
///
/// Pass [address]/[port] from the received [PacketBuffer] to [UdpSocket.send].
final class ConnectedPeer {
  /// 32-bit device identifier from [BroadcastPacket.deviceId].
  final int deviceId;

  /// Human readable device name from [BroadcastPacket.deviceName].
  final String deviceName;

  /// Last known endpoint of the peer. May change mid-session
  /// (e.g. mobile network switch); use [updateEndpoint] then.
  InternetAddress address;
  int port;

  /// Bearer token both sides adopted during the pairing handshake.
  /// Every data-channel packet must carry it to be attributed to this peer.
  final int sessionToken;

  /// Negotiated feed rate in Hz (see `supportedFeedRates`). Mutable: updated
  /// by the config handshake after the session is established.
  int rateHz;

  int? _lastSequence;

  /// Newest accepted data sequence, `null` before the first data packet.
  int? get lastSequence => _lastSequence;

  ConnectedPeer({
    required this.deviceId,
    required this.deviceName,
    required this.address,
    required this.port,
    required this.sessionToken,
    this.rateHz = 60,
  });

  /// Build a peer from a discovered [packet] received at
  /// ([address], [port]). The caller supplies [sessionToken].
  factory ConnectedPeer.fromBroadcast(
    BroadcastPacket packet, {
    required InternetAddress address,
    required int port,
    required int sessionToken,
  }) {
    return ConnectedPeer(
      deviceId: packet.deviceId,
      deviceName: packet.deviceName,
      address: address,
      port: port,
      sessionToken: sessionToken,
    );
  }

  /// Point at a new ([address], [port]).
  ///
  /// Returns `true` when the endpoint actually changed.
  bool updateEndpoint(InternetAddress address, int port) {
    if (address == this.address && port == this.port) return false;

    this.address = address;
    this.port = port;
    return true;
  }

  /// Accept [sequence] only when it is newer than anything seen before.
  ///
  /// The first sequence is always accepted; gaps are allowed (packet loss)
  /// but replays and stale packets are rejected.
  bool verifySequence(int sequence) {
    if (_lastSequence == null || sequence > _lastSequence!) {
      _lastSequence = sequence;
      return true;
    }

    return false;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ConnectedPeer &&
          other.runtimeType == runtimeType &&
          other.deviceId == deviceId);

  @override
  int get hashCode => deviceId.hashCode;

  @override
  String toString() =>
      'ConnectedPeer(deviceId: $deviceId, name: $deviceName, '
      'endpoint ${address.address}:$port, sessionToken: $sessionToken)';
}
