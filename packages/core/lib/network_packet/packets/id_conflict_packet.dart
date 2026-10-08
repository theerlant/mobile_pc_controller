import 'dart:typed_data';

import 'package:core/network_packet/packet_router.dart';
import 'package:core/network_packet/src/network_packet_base.dart';
import 'package:core/network_packet/src/network_packet_const.dart';
import 'package:core/network_packet/src/network_packet_types.dart';

/// Tells a device that its [deviceId] collides with another device
/// on the network. The receiver should regenerate its device id
/// (e.g. via `idGenerator()`) and re-broadcast.
final class IdConflictPacket extends HashedPacket {
  final int deviceId;

  const IdConflictPacket(this.deviceId) : super(packetTypeIdConflict);

  factory IdConflictPacket.fromBytes(Uint8List bytes) {
    if (bytes.length != 4) {
      throw RangeError.value(bytes.length, "bytes", bytesLengthErrMsg);
    }

    final byteData = ByteData.sublistView(bytes);

    return IdConflictPacket(byteData.getUint32(0, Endian.little));
  }

  @override
  Uint8List toBufferPayload() {
    return Uint8List.sublistView(
      ByteData(4)..setUint32(0, deviceId, Endian.little),
    );
  }

  @override
  void routeTo(PacketRouter router) {
    router.onIdConflict(this);
  }
}
