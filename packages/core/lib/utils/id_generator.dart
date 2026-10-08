import 'dart:math';

final _rng = Random.secure();

/// Generate 9 digits randomly generated id that fits well on 32 bit integer.
int idGenerator() {
  return _rng.nextInt(999999999);
}
