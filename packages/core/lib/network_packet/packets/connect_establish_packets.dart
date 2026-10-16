import 'dart:convert';
import 'dart:typed_data';

import 'package:core/network_packet/packet_router.dart';
import 'package:core/network_packet/packets/broadcast_packet.dart';
import 'package:core/network_packet/src/network_packet_base.dart';
import 'package:core/network_packet/src/network_packet_const.dart';
import 'package:core/network_packet/src/network_packet_types.dart';
import 'package:core/utils/pairing.dart';

/// Pairing handshake (protocol v101+):
///
/// 1. Mobile generates a 6-digit code, shows it on its screen, and sends
///    [ConnectRequestPacket]. Plan C: the request also carries [encCode], the
///    code obfuscated with a per-request pad, so the desktop can display it
///    for one-tap numeric comparison. Legacy requests omit it (`null`) and
///    fall back to manual typing.
/// 2. The desktop user either types the code they read off the phone screen
///    or taps "Match" when the decoded compare code matches the phone. Both
///    send [ConnectAcknowledgePacket.verify] carrying
///    `SHA256(code || requestId)` — proof of knowledge, never the code.
///    Deny (no match) sends [ConnectAcknowledgePacket.deny].
/// 3. Mobile checks the hash and answers [ConnectFinalPacket]. Only then do
///    both sides establish the session keyed by `sessionToken`.
///
/// The code is the *authentication*: whoever produces a valid hash saw the
/// requester's screen (typed) or confirmed both screens match (compare). The
/// `sessionToken` stays a bearer secret for the data channel afterwards (see
/// [pairingCodeHash] docs for the threat model).
final class ConnectRequestPacket extends HashedPacket {
  /// Desktop being asked, from its [BroadcastPacket].
  final int targetId;

  /// Fresh single-use nonce for this request. Binds the later code hash and
  /// scopes the mobile's verify-attempt budget.
  final int requestId;

  /// Mobile's own identity, so desktop can show *who* is asking.
  final int requesterId;
  final String requesterName;

  /// Bearer token for the data channel if pairing completes. Generated
  /// upfront by the requester; adopted as-is by both sides on accept.
  final int sessionToken;

  /// Obfuscated 6-digit code (`codeInt XOR pairingPad`), present only in
  /// Plan-C requests. `null` means legacy: no compare display, typing only.
  final int? encCode;

  const ConnectRequestPacket(
    this.targetId,
    this.requestId,
    this.requesterId,
    this.requesterName,
    this.sessionToken, {
    this.encCode,
  }) : super(packetTypeConnReq);

  /// Obfuscate [code] for [requestId]/[sessionToken] into an [encCode].
  ///
  /// Throws [ArgumentError] when [code] is not a 6-digit code.
  static int obscureCode(String code, int requestId, int sessionToken) {
    if (!isValidPairingCodeFormat(code)) {
      throw ArgumentError.value(code, 'code', 'must be a 6-digit code');
    }
    final codeInt = int.parse(code.trim());
    return codeInt ^ HashedPacket.pairingPad(requestId, sessionToken);
  }

  /// Decoded 6-digit compare code, or `null` when this is a legacy request
  /// ([encCode] absent) or the payload was tampered with (decodes out of
  /// the `0..999999` range).
  String? get compareCode {
    final enc = encCode;
    if (enc == null) return null;
    final decoded =
        (enc ^ HashedPacket.pairingPad(requestId, sessionToken)) & 0xFFFFFFFF;
    if (decoded >= 1000000) return null;
    return decoded.toString().padLeft(pairingCodeLength, '0');
  }

  /// Payload layout:
  /// `[targetId le32][requestId le32][requesterId le32][sessionToken le32]
  /// [nameLen u8][name utf8][encCode le32?]`.
  ///
  /// The trailing [encCode] is present only in Plan-C requests; legacy
  /// requests end after the name. Both share the same `nameLen` offset, so
  /// the two forms are unambiguous on the wire.
  ///
  /// Throws [RangeError] on any length mismatch.
  factory ConnectRequestPacket.fromBytes(Uint8List bytes) {
    if (bytes.length < 17) {
      throw RangeError.value(bytes.length, "bytes", bytesLengthErrMsg);
    }
    final byteData = ByteData.sublistView(bytes);
    final nameLength = byteData.getUint8(16);
    final hasCode = bytes.length == 21 + nameLength;
    if (bytes.length != 17 + nameLength && !hasCode) {
      throw RangeError.value(bytes.length, "bytes", bytesLengthErrMsg);
    }
    return ConnectRequestPacket(
      byteData.getUint32(0, Endian.little),
      byteData.getUint32(4, Endian.little),
      byteData.getUint32(8, Endian.little),
      utf8.decode(bytes.sublist(17, 17 + nameLength)),
      byteData.getUint32(12, Endian.little),
      encCode: hasCode
          ? byteData.getUint32(17 + nameLength, Endian.little)
          : null,
    );
  }

  @override
  Uint8List toBufferPayload() {
    Uint8List nameEncoded = utf8.encode(requesterName);
    if (nameEncoded.length > maxDeviceNameLength) {
      nameEncoded = nameEncoded.sublist(0, maxDeviceNameLength);
    }
    final builder = BytesBuilder(copy: false)
      ..add(
        (ByteData(16)
              ..setUint32(0, targetId, Endian.little)
              ..setUint32(4, requestId, Endian.little)
              ..setUint32(8, requesterId, Endian.little)
              ..setUint32(12, sessionToken, Endian.little))
            .buffer
            .asUint8List(),
      )
      ..addByte(nameEncoded.length)
      ..add(nameEncoded);
    final enc = encCode;
    if (enc != null) {
      builder.add(
        (ByteData(4)..setUint32(0, enc, Endian.little)).buffer.asUint8List(),
      );
    }
    return builder.takeBytes();
  }

  @override
  void routeTo(PacketRouter router) {
    router.onConnectRequest(this);
  }
}

final class ConnectAcknowledgePacket extends HashedPacket {
  final int requestId;

  /// `true` = user typed a code, check [codeHash]. `false` = denied outright.
  final bool status;

  /// `SHA256(code || requestId)`; present only when [status] is true.
  final Uint8List? codeHash;

  const ConnectAcknowledgePacket._(this.requestId, this.status, this.codeHash)
    : super(packetTypeConnAck);

  /// Deny without typing a code. Payload: `[requestId le32][status u8=0]`.
  const ConnectAcknowledgePacket.deny(int requestId)
    : this._(requestId, false, null);

  /// Submit a typed code for verification. Payload:
  /// `[requestId le32][status u8=1][codeHash 32B]`.
  factory ConnectAcknowledgePacket.verify({
    required int requestId,
    required Uint8List codeHash,
  }) {
    if (codeHash.length != 32) {
      throw ArgumentError.value(codeHash.length, "codeHash", "must be 32 bytes");
    }
    return ConnectAcknowledgePacket._(
      requestId,
      true,
      Uint8List.fromList(codeHash),
    );
  }

  factory ConnectAcknowledgePacket.fromBytes(Uint8List bytes) {
    final byteData = ByteData.sublistView(bytes);
    if (bytes.length == 5) {
      if (byteData.getUint8(4) != 0) {
        throw RangeError.value(bytes.length, "bytes", bytesLengthErrMsg);
      }
      return ConnectAcknowledgePacket.deny(
        byteData.getUint32(0, Endian.little),
      );
    }
    if (bytes.length == 5 + 32) {
      if (byteData.getUint8(4) == 0) {
        throw RangeError.value(bytes.length, "bytes", bytesLengthErrMsg);
      }
      return ConnectAcknowledgePacket.verify(
        requestId: byteData.getUint32(0, Endian.little),
        codeHash: Uint8List.sublistView(bytes, 5, 5 + 32),
      );
    }
    throw RangeError.value(bytes.length, "bytes", bytesLengthErrMsg);
  }

  @override
  Uint8List toBufferPayload() {
    final builder = BytesBuilder(copy: false)
      ..add(
        (ByteData(5)
              ..setUint32(0, requestId, Endian.little)
              ..setUint8(4, status ? 1 : 0))
            .buffer
            .asUint8List(),
      );
    if (status) builder.add(codeHash!);
    return builder.takeBytes();
  }

  @override
  void routeTo(PacketRouter router) {
    router.onConnectAcknowledge(this);
  }
}

/// Final verdict from the requester after checking the code hash.
///
/// Sent for every [ConnectAcknowledgePacket.verify]: `accepted=true` means
/// the hash matched and the session (keyed by the request's `sessionToken`)
/// is established on both sides. Payload: `[requestId le32][accepted u8]`.
final class ConnectFinalPacket extends HashedPacket {
  final int requestId;
  final bool accepted;

  const ConnectFinalPacket(this.requestId, this.accepted)
    : super(packetTypeConnFinal);

  factory ConnectFinalPacket.fromBytes(Uint8List bytes) {
    if (bytes.length != 5) {
      throw RangeError.value(bytes.length, "bytes", bytesLengthErrMsg);
    }
    final byteData = ByteData.sublistView(bytes);
    return ConnectFinalPacket(
      byteData.getUint32(0, Endian.little),
      byteData.getUint8(4) != 0,
    );
  }

  @override
  Uint8List toBufferPayload() {
    return Uint8List.sublistView(
      ByteData(5)
        ..setUint32(0, requestId, Endian.little)
        ..setUint8(4, accepted ? 1 : 0),
    );
  }

  @override
  void routeTo(PacketRouter router) {
    router.onConnectFinal(this);
  }
}
