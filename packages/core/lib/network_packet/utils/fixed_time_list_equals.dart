import 'dart:typed_data';

bool fixedTimeListEquals(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;

  int result = 0;

  for (int i = 0; i < a.length; i++) {
    result |= a[i] ^ b[i];
  }

  // If all XOR match, result will be 0.
  return result == 0;
}
