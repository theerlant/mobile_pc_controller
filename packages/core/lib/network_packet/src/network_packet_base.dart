import 'dart:convert';
import 'dart:typed_data';

import 'package:core/network_packet/packet_router.dart';
import 'package:core/network_packet/utils/fixed_time_list_equals.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

abstract class NetworkPacket {
  /// Packet type identifier
  final int packetType;

  /// Hard-coded app protocol versioning.
  ///
  /// Bump this whenever a packet layout changes: [resolveNetworkPacket]
  /// drops mismatched versions, so old and new builds refuse each other
  /// instead of misparsing.
  static const int version = 101;

  /// Length of the header buffer in bytes
  @protected
  static const headerLength = 2;

  const NetworkPacket(this.packetType);

  /// Convert packet data to buffer
  @protected
  Uint8List toBufferPayload();

  @protected
  @nonVirtual
  Uint8List headerBuffer() {
    return Uint8List.sublistView(
      ByteData(headerLength)
        ..setUint8(0, packetType)
        ..setUint8(1, version),
    );
  }

  /// Convert header data and append [toBufferPayload] data to buffer
  Uint8List toBuffer();

  /// Dispatch packet to the [router] to be executed
  void routeTo(PacketRouter router);
}

/// General Network Packet.
abstract base class GeneralPacket extends NetworkPacket {
  const GeneralPacket(super.packetType);

  @nonVirtual
  @override
  Uint8List toBuffer() {
    final builder = BytesBuilder(copy: false)
      ..add(headerBuffer())
      ..add(toBufferPayload());

    return builder.takeBytes();
  }
}

/// Hashed Network Packet. Generated buffer will always have
/// sha256 hash appended in the end.
abstract base class HashedPacket extends NetworkPacket {
  /// Hard-coded magic string
  @protected
  static final Uint8List magicStringBytes = utf8.encode(
    String.fromEnvironment(
      'MAGIC_STRING',
      defaultValue: "DEFAULT_NON_SECURE_MAGIC_STRING",
    ),
  );

  const HashedPacket(super.packetType);

  /// One-time pad for pairing-code obfuscation, bound to a single request.
  ///
  /// First 4 bytes of `SHA256(magic || requestId-le32 || sessionToken-le32)`
  /// as a little-endian u32. Fresh per request since `requestId` is
  /// single-use. This is obfuscation against casual sniffers, not encryption:
  /// the magic is baked into the app binary and extractable. Real MITM
  /// defense stays human comparison of the displayed codes.
  static int pairingPad(int requestId, int sessionToken) {
    final reqBytes = (ByteData(4)..setUint32(0, requestId, Endian.little))
        .buffer
        .asUint8List();
    final sesBytes = (ByteData(4)..setUint32(0, sessionToken, Endian.little))
        .buffer
        .asUint8List();
    final input = BytesBuilder(copy: false)
      ..add(magicStringBytes)
      ..add(reqBytes)
      ..add(sesBytes);
    final digest = sha256.convert(input.takeBytes()).bytes;
    return ByteData.sublistView(
      Uint8List.fromList(digest),
    ).getUint32(0, Endian.little);
  }

  @nonVirtual
  @override
  Uint8List toBuffer() {
    final header = headerBuffer();
    final payload = toBufferPayload();

    final hashInput = BytesBuilder(copy: false)
      ..add(payload)
      ..add(magicStringBytes);
    final hashBytes = Uint8List.fromList(
      sha256.convert(hashInput.takeBytes()).bytes,
    );

    final bufferBuilder = BytesBuilder(copy: false)
      ..add(header)
      ..add(payload)
      ..add(hashBytes);

    return bufferBuilder.takeBytes();
  }

  /// Compare if received [DataPacket] match its raw [entireBuffer] hash
  ///
  /// [secure] determine whether the comparison done on fixed time
  /// or immediate exit.
  @nonVirtual
  bool isHashValid(Uint8List entireBuffer, {bool secure = false}) {
    final receivedHashBytes = entireBuffer.sublist(entireBuffer.length - 32);

    final payload = toBufferPayload();
    final hashInput = BytesBuilder(copy: false)
      ..add(payload)
      ..add(HashedPacket.magicStringBytes);
    final hashBytes = Uint8List.fromList(
      sha256.convert(hashInput.takeBytes()).bytes,
    );

    return secure
        ? fixedTimeListEquals(receivedHashBytes, hashBytes)
        : listEquals(receivedHashBytes, hashBytes);
  }
}
