import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

final _secureRng = Random.secure();

final _codeFormat = RegExp(r'^\d{6}$');

/// Number of digits in a pairing code.
const pairingCodeLength = 6;

/// Generate a 6-digit pairing code (`000000`–`999999`) with a secure RNG.
///
/// Leading zeros are allowed, so the code space is the full 10^6. Always
/// keep the code as a [String]: parsing it to an `int` would drop leading
/// zeros and break [pairingCodeHash].
String generatePairingCode() {
  return _secureRng.nextInt(1000000).toString().padLeft(pairingCodeLength, '0');
}

/// Generate a full-range 32-bit token (request ids, session tokens).
int generateToken32() {
  return (_secureRng.nextInt(0x10000) << 16) | _secureRng.nextInt(0x10000);
}

/// Whether [code] (after trimming surrounding whitespace) is a 6-digit code.
bool isValidPairingCodeFormat(String code) {
  return _codeFormat.hasMatch(code.trim());
}

/// Commitment proving knowledge of [code] for [requestId] without revealing it.
///
/// `SHA256(utf8(code) || requestId-le32)`. Binding the request id makes the
/// hash single-use: it cannot be replayed against a different request.
///
/// NOTE: a 6-digit code has ~20 bits of entropy, so this hash falls instantly
/// to *offline* brute force once observed. Its job is not secrecy — it is
/// authentication: only someone who read the code off the requester's screen
/// can produce it within the request's lifetime. Security therefore rests on
/// single-use request ids, short request expiry, and a small per-request
/// attempt budget (see `maxVerifyAttempts`), which together make blind online
/// guessing infeasible (3/10^6 per request).
Uint8List pairingCodeHash(String code, int requestId) {
  final codeBytes = utf8.encode(code.trim());
  final idBytes = ByteData(4)..setUint32(0, requestId, Endian.little);
  final input = BytesBuilder(copy: false)
    ..add(codeBytes)
    ..add(idBytes.buffer.asUint8List());
  return Uint8List.fromList(sha256.convert(input.takeBytes()).bytes);
}
