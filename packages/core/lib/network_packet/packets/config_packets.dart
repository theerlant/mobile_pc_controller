import 'dart:typed_data';

import 'package:core/network_packet/packet_router.dart';
import 'package:core/network_packet/src/network_packet_base.dart';
import 'package:core/network_packet/src/network_packet_const.dart';
import 'package:core/network_packet/src/network_packet_types.dart';

/// Feed rates (data packets per second) the protocol supports.
///
/// Anything else is rejected at parse time: the set is fixed because above
/// ~120Hz a phone link (typically ~10ms one-way) just queues stale packets.
const supportedFeedRates = [60, 90, 120];

/// Whether [rateHz] is a supported feed rate.
bool isSupportedFeedRate(int rateHz) => supportedFeedRates.contains(rateHz);

/// Feed-rate negotiation (mobile/feeder → desktop/client), sent after the
/// session is established and re-sent for mid-session changes.
///
/// The feeder proposes [rateHz]; the desktop answers [ConfigAckPacket].
/// Retransmitted by the sender until acked: UDP itself is unreliable.
///
/// Payload: `[sessionToken le32][requestId le32][rateHz le16]`.
final class ConfigPacket extends HashedPacket {
  final int sessionToken;
  final int requestId;
  final int rateHz;

  ConfigPacket(this.sessionToken, this.requestId, this.rateHz)
    : super(packetTypeConfig) {
    if (!isSupportedFeedRate(rateHz)) {
      throw ArgumentError.value(rateHz, 'rateHz', 'unsupported feed rate');
    }
  }

  factory ConfigPacket.fromBytes(Uint8List bytes) {
    if (bytes.length != 10) {
      throw RangeError.value(bytes.length, "bytes", bytesLengthErrMsg);
    }
    final byteData = ByteData.sublistView(bytes);
    final rateHz = byteData.getUint16(8, Endian.little);
    if (!isSupportedFeedRate(rateHz)) {
      throw RangeError.value(rateHz, "rateHz", "unsupported feed rate");
    }
    return ConfigPacket(
      byteData.getUint32(0, Endian.little),
      byteData.getUint32(4, Endian.little),
      rateHz,
    );
  }

  @override
  Uint8List toBufferPayload() {
    return Uint8List.sublistView(
      ByteData(10)
        ..setUint32(0, sessionToken, Endian.little)
        ..setUint32(4, requestId, Endian.little)
        ..setUint16(8, rateHz, Endian.little),
    );
  }

  @override
  void routeTo(PacketRouter router) {
    router.onConfig(this);
  }
}

/// Verdict on a [ConfigPacket] (desktop/client → mobile/feeder).
///
/// [accepted] with [rateHz] echoed confirms the rate; a denial keeps the
/// previous rate in effect on both sides.
///
/// Payload: `[requestId le32][rateHz le16][accepted u8]`.
final class ConfigAckPacket extends HashedPacket {
  final int requestId;
  final int rateHz;
  final bool accepted;

  ConfigAckPacket(this.requestId, this.rateHz, this.accepted)
    : super(packetTypeConfigAck) {
    if (!isSupportedFeedRate(rateHz)) {
      throw ArgumentError.value(rateHz, 'rateHz', 'unsupported feed rate');
    }
  }

  factory ConfigAckPacket.fromBytes(Uint8List bytes) {
    if (bytes.length != 7) {
      throw RangeError.value(bytes.length, "bytes", bytesLengthErrMsg);
    }
    final byteData = ByteData.sublistView(bytes);
    final rateHz = byteData.getUint16(4, Endian.little);
    if (!isSupportedFeedRate(rateHz)) {
      throw RangeError.value(rateHz, "rateHz", "unsupported feed rate");
    }
    return ConfigAckPacket(
      byteData.getUint32(0, Endian.little),
      rateHz,
      byteData.getUint8(6) != 0,
    );
  }

  @override
  Uint8List toBufferPayload() {
    return Uint8List.sublistView(
      ByteData(7)
        ..setUint32(0, requestId, Endian.little)
        ..setUint16(4, rateHz, Endian.little)
        ..setUint8(6, accepted ? 1 : 0),
    );
  }

  @override
  void routeTo(PacketRouter router) {
    router.onConfigAck(this);
  }
}
