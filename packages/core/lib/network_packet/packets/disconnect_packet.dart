import 'dart:typed_data';

import 'package:core/network_packet/packet_router.dart';
import 'package:core/network_packet/src/network_packet_base.dart';
import 'package:core/network_packet/src/network_packet_const.dart';
import 'package:core/network_packet/src/network_packet_types.dart';

final class DisconnectPacket extends HashedPacket {
  final int sessionToken;

  const DisconnectPacket(this.sessionToken) : super(packetTypeDisconnect);

  factory DisconnectPacket.fromBytes(Uint8List bytes) {
    if (bytes.length != 4) {
      throw RangeError.value(bytes.length, "bytes", bytesLengthErrMsg);
    }

    final byteData = ByteData.sublistView(bytes);

    return DisconnectPacket(byteData.getUint32(0, Endian.little));
  }

  @override
  Uint8List toBufferPayload() {
    return Uint8List.sublistView(
      ByteData(4)..setUint32(0, sessionToken, Endian.little),
    );
  }

  @override
  void routeTo(PacketRouter router) {
    router.onDisconnectRequest(this);
  }
}
