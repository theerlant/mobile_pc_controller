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

  /// 6 * 32bit float + 32bit button bitflag + 32bit dpad
  static const int bytesLength = (6 * 4) + 4 + 4;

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

  /// Create bytes data from current state.
  Uint8List toBytes() {
    final byteData = ByteData(bytesLength);

    byteData.setFloat32(0, x, Endian.little);
    byteData.setFloat32(4, y, Endian.little);
    byteData.setFloat32(8, z, Endian.little);
    byteData.setFloat32(12, rx, Endian.little);
    byteData.setFloat32(16, ry, Endian.little);
    byteData.setFloat32(20, rz, Endian.little);
    byteData.setUint32(24, buttons, Endian.little);
    byteData.setInt32(28, dpad, Endian.little);

    return byteData.buffer.asUint8List();
  }

  /// Create instance from [bytes].
  ///
  /// Throw [RangeError] if received [bytes.lengthInBytes] is not as expected.
  ///
  /// The actual bytes data is unchecked. If the resulting members show
  /// garbage data, the received buffer might be wrong.
  static GenericInputState fromUint8List(Uint8List bytes) {
    if (bytes.lengthInBytes != bytesLength) {
      throw RangeError.value(
        bytes.lengthInBytes,
        "bytes",
        "Received bytes length (${bytes.lengthInBytes} bytes) is not of correct byte length!",
      );
    }

    final byteData = ByteData.sublistView(bytes);

    return GenericInputState(
      x: byteData.getFloat32(0, Endian.little),
      y: byteData.getFloat32(4, Endian.little),
      z: byteData.getFloat32(8, Endian.little),
      rx: byteData.getFloat32(12, Endian.little),
      ry: byteData.getFloat32(16, Endian.little),
      rz: byteData.getFloat32(20, Endian.little),
      buttons: byteData.getUint32(24, Endian.little),
      dpad: byteData.getInt32(28, Endian.little),
    );
  }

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

  @override
  bool operator ==(Object other) {
    return other is GenericInputState &&
        other.x == x &&
        other.y == y &&
        other.z == z &&
        other.rx == rx &&
        other.ry == ry &&
        other.rz == rz &&
        other.buttons == buttons &&
        other.dpad == dpad;
  }

  @override
  int get hashCode => Object.hash(x, y, z, rx, ry, rz, buttons, dpad);
}
