import 'package:flutter/foundation.dart';

@immutable
class GenericInputState {
  final double x;
  final double y;
  final double z;
  final double rx;
  final double ry;
  final double rz;
  final int buttons;
  final int dpad;

  const GenericInputState({
    required this.x,
    required this.y,
    required this.z,
    required this.rx,
    required this.ry,
    required this.rz,
    required this.buttons,
    required this.dpad,
  });

  static const GenericInputState neutral = GenericInputState(
    x: 0,
    y: 0,
    z: 0,
    rx: 0,
    ry: 0,
    rz: 0,
    buttons: 0,
    dpad: -1,
  );

  GenericInputState copyWith({
    double? x,
    double? y,
    double? z,
    double? rx,
    double? ry,
    double? rz,
    int? buttons,
    int? dpad,
  }) {
    return GenericInputState(
      x: x ?? this.x,
      y: y ?? this.y,
      z: z ?? this.z,
      rx: rx ?? this.rx,
      ry: ry ?? this.ry,
      rz: rz ?? this.rz,
      buttons: buttons ?? this.buttons,
      dpad: dpad ?? this.dpad,
    );
  }
}
