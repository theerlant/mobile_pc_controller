import 'dart:io';
import 'dart:typed_data';

import 'package:core/network_packet/utils/fixed_time_list_equals.dart';
import 'package:core/udp/connected_peer.dart';
import 'package:core/utils/pairing.dart';

/// The peer a pairing request is aimed at.
///
/// [deviceId] is `0` for manual connections, where the desktop is addressed by
/// endpoint and answers as a wildcard target.
final class PairingTarget {
  const PairingTarget({
    required this.deviceId,
    required this.deviceName,
    required this.address,
    required this.port,
  });

  final int deviceId;
  final String deviceName;
  final InternetAddress address;
  final int port;

  bool get isManual => deviceId == 0;
}

/// An outbound pairing request waiting for the desktop's verdict.
///
/// Owns the request identity, the code shown on screen and the verify-attempt
/// budget. The server owns the timer and the packets; this class only answers
/// "does this proof match, and may the desktop try again?".
final class PairingSession {
  PairingSession({
    required this.peer,
    required this.code,
    required this.requestId,
    required this.maxVerifyAttempts,
  }) {
    if (maxVerifyAttempts < 1) {
      throw ArgumentError.value(
        maxVerifyAttempts,
        'maxVerifyAttempts',
        'must be >= 1',
      );
    }
  }

  /// The peer-to-be, carrying the proposed session token.
  final ConnectedPeer peer;

  PairingTarget get target => PairingTarget(
    deviceId: peer.deviceId,
    deviceName: peer.deviceName,
    address: peer.address,
    port: peer.port,
  );

  /// 6-digit code the desktop shows for comparison.
  final String code;

  /// Single-use id tying the acknowledge packets to this request.
  final int requestId;

  /// How many wrong codes may be submitted before the request dies.
  final int maxVerifyAttempts;

  int _attempts = 0;

  /// Verifications consumed so far (wrong or right).
  int get attempts => _attempts;

  /// Whether the attempt budget is spent.
  bool get isExhausted => _attempts >= maxVerifyAttempts;

  /// Check [codeHash] against this request's code.
  ///
  /// Returns `true` on a match, `false` when the budget is spent, and `null`
  /// when the code was wrong but the desktop may still retry. Every call
  /// consumes one attempt.
  bool? verify(Uint8List codeHash) {
    _attempts++;
    final matches = fixedTimeListEquals(
      codeHash,
      pairingCodeHash(code, requestId),
    );
    if (matches) return true;
    return isExhausted ? false : null;
  }
}
