class XInputState {
  final double leftThumbX;
  final double leftThumbY;
  final double rightThumbX;
  final double rightThumbY;
  final double leftTrigger;
  final double rightTrigger;
  final int buttons;
  // Dpads are button mask in XINPUT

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
}
