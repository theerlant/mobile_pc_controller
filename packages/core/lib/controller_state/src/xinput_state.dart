import 'dart:typed_data';

class XInputState {
  final double leftThumbX;
  final double leftThumbY;
  final double rightThumbX;
  final double rightThumbY;
  final double leftTrigger;
  final double rightTrigger;
  final int buttons;
  // Dpads are button mask in XINPUT

  /// 6 32 bit Axis (2 * 2 thumbsticks + 2 triggers) + 16 bit buttons bitflag.
  static const int bytesLength = (6 * 4) + 2;

  const XInputState({
    required this.leftThumbX,
    required this.leftThumbY,
    required this.rightThumbX,
    required this.rightThumbY,
    required this.leftTrigger,
    required this.rightTrigger,
    required this.buttons,
  });

  static const XInputState neutral = XInputState(
    leftThumbX: 0,
    leftThumbY: 0,
    rightThumbX: 0,
    rightThumbY: 0,
    leftTrigger: 0,
    rightTrigger: 0,
    buttons: 0,
  );

  /// Create bytes data from current state.
  Uint8List toBytes() {
    final byteData = ByteData(bytesLength);

    byteData.setFloat32(0, leftThumbX, Endian.little);
    byteData.setFloat32(4, leftThumbY, Endian.little);
    byteData.setFloat32(8, rightThumbX, Endian.little);
    byteData.setFloat32(12, rightThumbY, Endian.little);
    byteData.setFloat32(16, leftTrigger, Endian.little);
    byteData.setFloat32(20, rightTrigger, Endian.little);
    byteData.setUint16(24, buttons, Endian.little);

    return byteData.buffer.asUint8List();
  }

  /// Create instance from [bytes].
  ///
  /// Throw [RangeError] if received [bytes.lengthInBytes] is not as expected.
  ///
  /// The actual bytes data is unchecked. If the resulting members show
  /// garbage data, the received buffer might be wrong.
  static XInputState fromUint8List(Uint8List bytes) {
    if (bytes.lengthInBytes != bytesLength) {
      throw RangeError.value(
        bytes.lengthInBytes,
        "bytes",
        "Received bytes length (${bytes.lengthInBytes} bytes) is not of correct byte length!",
      );
    }

    final byteData = ByteData.sublistView(bytes);

    return XInputState(
      leftThumbX: byteData.getFloat32(0, Endian.little),
      leftThumbY: byteData.getFloat32(4, Endian.little),
      rightThumbX: byteData.getFloat32(8, Endian.little),
      rightThumbY: byteData.getFloat32(12, Endian.little),
      leftTrigger: byteData.getFloat32(16, Endian.little),
      rightTrigger: byteData.getFloat32(20, Endian.little),
      buttons: byteData.getUint16(24, Endian.little),
    );
  }

  XInputState copyWith({
    double? leftThumbX,
    double? leftThumbY,
    double? rightThumbX,
    double? rightThumbY,
    double? leftTrigger,
    double? rightTrigger,
    int? buttons,
  }) {
    return XInputState(
      leftThumbX: leftThumbX ?? this.leftThumbX,
      leftThumbY: leftThumbY ?? this.leftThumbY,
      rightThumbX: rightThumbX ?? this.rightThumbX,
      rightThumbY: rightThumbY ?? this.rightThumbY,
      leftTrigger: leftTrigger ?? this.leftTrigger,
      rightTrigger: rightTrigger ?? this.rightTrigger,
      buttons: buttons ?? this.buttons,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is XInputState &&
        other.leftThumbX == leftThumbX &&
        other.leftThumbY == leftThumbY &&
        other.rightThumbX == rightThumbX &&
        other.rightThumbY == rightThumbY &&
        other.leftTrigger == leftTrigger &&
        other.rightTrigger == rightTrigger &&
        other.buttons == buttons;
  }

  @override
  int get hashCode => Object.hash(
    leftThumbX,
    leftThumbY,
    rightThumbX,
    rightThumbY,
    leftTrigger,
    rightTrigger,
    buttons,
  );
}
