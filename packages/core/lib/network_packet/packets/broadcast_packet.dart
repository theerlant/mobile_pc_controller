import 'dart:convert';
import 'dart:typed_data';

import 'package:core/network_packet/packet_router.dart';
import 'package:core/network_packet/src/network_packet_base.dart';
import 'package:core/network_packet/src/network_packet_const.dart';
import 'package:core/network_packet/src/network_packet_types.dart';

const maxDeviceNameLength = 124;

/// Packet to tell nearby devices about the running device identity.
/// Id should be generated with [idGenerator] to ensure matching length.
final class BroadcastPacket extends GeneralPacket {
  /// 8 digits identifier on a single 32 bit integer.
  final int deviceId;

  /// Human readable Device name.
  final String deviceName;

  /// [deviceId] is unsigned 32 bit integer and [deviceName] max length is 124 characters.
  /// Both will be truncated if exceed the type / length limitation.
  ///
  /// The resulting buffer looks like this:
  ///
  /// 2 Bytes Header + 4 Bytes [deviceId] + 1 Byte [deviceName] length + N Bytes [deviceName]
  const BroadcastPacket(this.deviceId, this.deviceName)
    : super(packetTypeBroadcast);

  factory BroadcastPacket.fromBytes(Uint8List bytes) {
    if (bytes.length < 5) {
      throw RangeError.value(bytes.length, "bytes", bytesLengthErrMsg);
    }

    final byteData = ByteData.sublistView(bytes);

    final deviceNameLength = byteData.getUint8(4);

    if (bytes.length != 4 + 1 + deviceNameLength) {
      throw RangeError.value(bytes.length, "bytes", bytesLengthErrMsg);
    }

    final deviceName = utf8.decode(bytes.sublist(5, 5 + deviceNameLength));

    return BroadcastPacket(byteData.getUint32(0, Endian.little), deviceName);
  }

  @override
  Uint8List toBufferPayload() {
    Uint8List deviceNameEncoded = utf8.encode(deviceName);

    if (deviceNameEncoded.length > maxDeviceNameLength) {
      deviceNameEncoded = deviceNameEncoded.sublist(0, maxDeviceNameLength);
    }

    final builder = BytesBuilder();

    // Add the 32-bit deviceId
    final idBytes = ByteData(4)..setUint32(0, deviceId, Endian.little);
    builder.add(idBytes.buffer.asUint8List());

    // Add the 8-bit integer (1 byte) for the device name length
    builder.addByte(deviceNameEncoded.length);

    // Add the UTF-8 device name bytes
    builder.add(deviceNameEncoded);

    return builder.takeBytes();
  }

  @override
  void routeTo(PacketRouter router) {
    router.onBroadcast(this);
  }
}
