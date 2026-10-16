import 'dart:typed_data';

import 'package:core/controller_state/controller_state.dart';
import 'package:core/network_packet/packet_router.dart';
import 'package:core/network_packet/src/network_packet_base.dart';
import 'package:core/network_packet/src/network_packet_const.dart';
import 'package:core/network_packet/src/network_packet_types.dart';
import 'package:flutter/foundation.dart';

final class DataPacket extends HashedPacket {
  final int sequence;

  /// Session token of the pairing this data belongs to.
  /// Lets the receiver attribute the packet to a [ConnectedPeer].
  final int sessionToken;

  final ControllerState stateData;

  const DataPacket(this.sequence, this.sessionToken, this.stateData)
    : super(packetTypeData);

  /// Payload layout is the reverse of [toBufferPayload]:
  /// 8-byte little-endian [sequence], 4-byte little-endian [sessionToken],
  /// followed by [ControllerState] bytes.
  ///
  /// Throw [RangeError] if [bytes] length is not
  /// `8 + 4 + ControllerState.bytesLength`.
  factory DataPacket.fromBytes(Uint8List bytes) {
    if (bytes.lengthInBytes != 8 + 4 + ControllerState.bytesLength) {
      throw RangeError.value(bytes.lengthInBytes, "bytes", bytesLengthErrMsg);
    }

    final byteData = ByteData.sublistView(bytes, 0, 8 + 4);

    return DataPacket(
      byteData.getUint64(0, Endian.little),
      byteData.getUint32(8, Endian.little),
      ControllerState.fromBytes(bytes.sublist(8 + 4)),
    );
  }

  @override
  Uint8List toBufferPayload() {
    final stateBytes = stateData.toBytes();

    final payload = Uint8List(8 + 4 + stateBytes.length);

    payload.buffer.asByteData()
      ..setUint64(0, sequence, Endian.little)
      ..setUint32(8, sessionToken, Endian.little);

    payload.setRange(8 + 4, payload.length, stateBytes);

    return payload;
  }

  @override
  void routeTo(PacketRouter router) {
    router.onData(this);
  }
}
