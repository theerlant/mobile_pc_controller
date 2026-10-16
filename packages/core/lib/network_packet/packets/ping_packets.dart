import 'dart:typed_data';

import 'package:core/network_packet/packet_router.dart';
import 'package:core/network_packet/src/network_packet_base.dart';
import 'package:core/network_packet/src/network_packet_const.dart';
import 'package:core/network_packet/src/network_packet_types.dart';

/// Round-trip latency probe (mobile/feeder → desktop/client).
///
/// Carries the sender's `sessionToken` for attribution, a sender-scoped
/// [pingId] to match the reply, and the sender's microsecond timestamp
/// ([tSendUs], e.g. `DateTime.now().microsecondsSinceEpoch`). RTT needs only
/// the sender's clock, so no clock sync between devices is required.
///
/// [clockOffsetUs] carries the sender's latest estimate of
/// `desktopClock - mobileClock` (see `Server` offset tracking): the desktop
/// subtracts it to display the feeder→desktop one-way latency. `0` when
/// unknown (e.g. legacy senders): the desktop then assumes synced clocks.
///
/// Payload: `[sessionToken le32][pingId le32][tSendUs le64][clockOffsetUs le64]`.
final class PingPacket extends HashedPacket {
  final int sessionToken;
  final int pingId;
  final int tSendUs;
  final int clockOffsetUs;

  const PingPacket(
    this.sessionToken,
    this.pingId,
    this.tSendUs, {
    this.clockOffsetUs = 0,
  }) : super(packetTypePing);

  factory PingPacket.fromBytes(Uint8List bytes) {
    if (bytes.length != 24) {
      throw RangeError.value(bytes.length, "bytes", bytesLengthErrMsg);
    }
    final byteData = ByteData.sublistView(bytes);
    return PingPacket(
      byteData.getUint32(0, Endian.little),
      byteData.getUint32(4, Endian.little),
      byteData.getUint64(8, Endian.little),
      clockOffsetUs: byteData.getInt64(16, Endian.little),
    );
  }

  @override
  Uint8List toBufferPayload() {
    return Uint8List.sublistView(
      ByteData(24)
        ..setUint32(0, sessionToken, Endian.little)
        ..setUint32(4, pingId, Endian.little)
        ..setUint64(8, tSendUs, Endian.little)
        ..setInt64(16, clockOffsetUs, Endian.little),
    );
  }

  @override
  void routeTo(PacketRouter router) {
    router.onPing(this);
  }
}

/// Immediate reply to a [PingPacket] (desktop/client → mobile/feeder).
///
/// Echoes [pingId] and [tSendUs] so the sender can match the reply and
/// compute `RTT = nowUs - tSendUs`. [tRecvUs] is the replier's receive
/// timestamp: `tRecvUs - tSendUs` mixes clock offset in, but the delta
/// between two pongs' processing spans is still meaningful.
///
/// Payload: `[sessionToken le32][pingId le32][tSendUs le64][tRecvUs le64]`.
final class PongPacket extends HashedPacket {
  final int sessionToken;
  final int pingId;
  final int tSendUs;
  final int tRecvUs;

  const PongPacket(this.sessionToken, this.pingId, this.tSendUs, this.tRecvUs)
    : super(packetTypePong);

  factory PongPacket.fromBytes(Uint8List bytes) {
    if (bytes.length != 24) {
      throw RangeError.value(bytes.length, "bytes", bytesLengthErrMsg);
    }
    final byteData = ByteData.sublistView(bytes);
    return PongPacket(
      byteData.getUint32(0, Endian.little),
      byteData.getUint32(4, Endian.little),
      byteData.getUint64(8, Endian.little),
      byteData.getUint64(16, Endian.little),
    );
  }

  @override
  Uint8List toBufferPayload() {
    return Uint8List.sublistView(
      ByteData(24)
        ..setUint32(0, sessionToken, Endian.little)
        ..setUint32(4, pingId, Endian.little)
        ..setUint64(8, tSendUs, Endian.little)
        ..setUint64(16, tRecvUs, Endian.little),
    );
  }

  @override
  void routeTo(PacketRouter router) {
    router.onPong(this);
  }
}
