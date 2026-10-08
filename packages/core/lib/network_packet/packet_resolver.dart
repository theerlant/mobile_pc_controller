import 'dart:typed_data';

import 'package:core/controller_state/controller_state.dart';
import 'package:core/network_packet/packets/broadcast_packet.dart';
import 'package:core/network_packet/packets/connect_establish_packets.dart';
import 'package:core/network_packet/packets/data_packet.dart';
import 'package:core/network_packet/packets/disconnect_packet.dart';
import 'package:core/network_packet/packets/heartbeat_packet.dart';
import 'package:core/network_packet/packets/id_conflict_packet.dart';
import 'package:core/network_packet/src/network_packet_base.dart';
import 'package:core/network_packet/src/network_packet_types.dart';

/// Resolve raw datagram [bytes] into a [NetworkPacket].
///
/// Returns `null` when the bytes cannot be resolved: too short, version
/// mismatch, unknown packet type, malformed payload, or invalid hash
/// (hashes are verified in constant time).
NetworkPacket? resolveNetworkPacket(Uint8List bytes) {
  // Every packet starts with a 2-byte [packetType, version] header.
  if (bytes.length < 2) return null;
  if (bytes[1] != NetworkPacket.version) return null;

  switch (bytes[0]) {
    case packetTypeBroadcast:
      try {
        return BroadcastPacket.fromBytes(Uint8List.sublistView(bytes, 2));
      } catch (_) {
        return null;
      }
    case packetTypeConnReq:
      return _resolveHashed(bytes, 8, ConnectRequestPacket.fromBytes);
    case packetTypeConnAck:
      return _resolveHashed(bytes, 5, ConnectAcknowledgePacket.fromBytes);
    case packetTypeData:
      return _resolveHashed(
        bytes,
        8 + 4 + ControllerState.bytesLength,
        DataPacket.fromBytes,
      );
    case packetTypeHeartbeat:
      return _resolveHashed(bytes, 4, HeartbeatPacket.fromBytes);
    case packetTypeIdConflict:
      return _resolveHashed(bytes, 4, IdConflictPacket.fromBytes);
    case packetTypeDisconnect:
      return _resolveHashed(bytes, 4, DisconnectPacket.fromBytes);
    default:
      return null;
  }
}

/// Parse a hashed packet payload of [payloadLength] bytes and accept it only
/// when its trailing 32-byte sha256 matches.
T? _resolveHashed<T extends HashedPacket>(
  Uint8List bytes,
  int payloadLength,
  T Function(Uint8List payload) parse,
) {
  if (bytes.length != 2 + payloadLength + 32) return null;

  try {
    final packet = parse(Uint8List.sublistView(bytes, 2, bytes.length - 32));
    return packet.isHashValid(bytes, secure: true) ? packet : null;
  } catch (_) {
    return null;
  }
}
