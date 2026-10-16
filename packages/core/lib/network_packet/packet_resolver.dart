import 'dart:typed_data';

import 'package:core/controller_state/controller_state.dart';
import 'package:core/network_packet/packets/broadcast_packet.dart';
import 'package:core/network_packet/packets/config_packets.dart';
import 'package:core/network_packet/packets/connect_establish_packets.dart';
import 'package:core/network_packet/packets/data_packet.dart';
import 'package:core/network_packet/packets/disconnect_packet.dart';
import 'package:core/network_packet/packets/heartbeat_packet.dart';
import 'package:core/network_packet/packets/id_conflict_packet.dart';
import 'package:core/network_packet/packets/ping_packets.dart';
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
      return _resolveHashedRanged(
        bytes,
        17,
        21 + maxDeviceNameLength,
        ConnectRequestPacket.fromBytes,
      );
    case packetTypeConnAck:
      return _resolveHashedAnyOf(
        bytes,
        const [5, 5 + 32],
        ConnectAcknowledgePacket.fromBytes,
      );
    case packetTypeConnFinal:
      return _resolveHashed(bytes, 5, ConnectFinalPacket.fromBytes);
    case packetTypeData:
      return _resolveHashed(
        bytes,
        8 + 4 + ControllerState.bytesLength,
        DataPacket.fromBytes,
      );
    case packetTypeHeartbeat:
      return _resolveHashed(bytes, 4, HeartbeatPacket.fromBytes);
    case packetTypePing:
      return _resolveHashed(bytes, 24, PingPacket.fromBytes);
    case packetTypePong:
      return _resolveHashed(bytes, 24, PongPacket.fromBytes);
    case packetTypeConfig:
      return _resolveHashed(bytes, 10, ConfigPacket.fromBytes);
    case packetTypeConfigAck:
      return _resolveHashed(bytes, 7, ConfigAckPacket.fromBytes);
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

/// Like [_resolveHashed] for variable-length payloads (e.g. embedded names):
/// accept any total length whose payload falls in `[minPayload, maxPayload]`.
/// The parser itself still enforces exact internal structure.
T? _resolveHashedRanged<T extends HashedPacket>(
  Uint8List bytes,
  int minPayload,
  int maxPayload,
  T Function(Uint8List payload) parse,
) {
  final payloadLength = bytes.length - 2 - 32;
  if (payloadLength < minPayload || payloadLength > maxPayload) return null;

  try {
    final packet = parse(Uint8List.sublistView(bytes, 2, bytes.length - 32));
    return packet.isHashValid(bytes, secure: true) ? packet : null;
  } catch (_) {
    return null;
  }
}

/// Like [_resolveHashed] when the payload has one of several exact lengths
/// (e.g. deny vs. verify acknowledges).
T? _resolveHashedAnyOf<T extends HashedPacket>(
  Uint8List bytes,
  List<int> payloadLengths,
  T Function(Uint8List payload) parse,
) {
  final payloadLength = bytes.length - 2 - 32;
  if (!payloadLengths.contains(payloadLength)) return null;

  try {
    final packet = parse(Uint8List.sublistView(bytes, 2, bytes.length - 32));
    return packet.isHashValid(bytes, secure: true) ? packet : null;
  } catch (_) {
    return null;
  }
}
