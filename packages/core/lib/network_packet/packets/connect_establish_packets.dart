import 'dart:typed_data';

import 'package:core/network_packet/packet_router.dart';
import 'package:core/network_packet/src/network_packet_base.dart';
import 'package:core/network_packet/src/network_packet_const.dart';
import 'package:core/network_packet/src/network_packet_types.dart';
import 'package:flutter/foundation.dart';

final class ConnectRequestPacket extends HashedPacket {
  final int targetId;
  final int confCode;

  const ConnectRequestPacket(this.targetId, this.confCode)
    : super(packetTypeConnReq);

  factory ConnectRequestPacket.fromBytes(Uint8List bytes) {
    if (bytes.length != 8) {
      throw RangeError.value(bytes.length, "bytes", bytesLengthErrMsg);
    }

    final byteData = ByteData.sublistView(bytes);

    return ConnectRequestPacket(
      byteData.getUint32(0, Endian.little),
      byteData.getUint32(4, Endian.little),
    );
  }

  @override
  Uint8List toBufferPayload() {
    return Uint8List.sublistView(
      ByteData(4 + 4)
        ..setUint32(0, targetId, Endian.little)
        ..setUint32(4, confCode, Endian.little),
    );
  }

  @override
  void routeTo(PacketRouter router) {
    router.onConnectRequest(this);
  }
}

final class ConnectAcknowledgePacket extends HashedPacket {
  final int confCode;
  final bool status;

  const ConnectAcknowledgePacket(this.confCode, this.status)
    : super(packetTypeConnAck);

  factory ConnectAcknowledgePacket.fromBytes(Uint8List bytes) {
    if (bytes.length != 5) {
      throw RangeError.value(bytes.length, "bytes", bytesLengthErrMsg);
    }

    final byteData = ByteData.sublistView(bytes);

    return ConnectAcknowledgePacket(
      byteData.getUint32(0, Endian.little),
      byteData.getUint8(4) != 0,
    );
  }

  @override
  Uint8List toBufferPayload() {
    return Uint8List.sublistView(
      ByteData(4 + 1)
        ..setUint32(0, confCode, Endian.little)
        ..setUint8(4, status ? 1 : 0),
    );
  }

  @override
  void routeTo(PacketRouter router) {
    router.onConnectAcknowledge(this);
  }
}
