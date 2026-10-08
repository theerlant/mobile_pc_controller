import 'dart:typed_data';

import 'package:core/controller_state/src/generic_state.dart';
import 'package:core/controller_state/src/xinput_state.dart';
import 'package:flutter/foundation.dart';

/// Holds immutable state of the virtual controller
///
/// It contains both vJoy axis and xInput state,
/// whether the user configures the feeder client to only use one types.
///
/// vJoy device contains
/// `6 axis + 32 buttons + 1 continuous dpad`
///
/// XInput device contains
/// `6 axis [Thumbsticks + Triggers] + 11 buttons + 4 dpad directions`
///
/// All axis values are normalized
/// and must be converted by the interfaces' API.
@immutable
class ControllerState {
  final GenericInputState genericState;
  final XInputState xinputState;

  const ControllerState({
    required this.genericState,
    required this.xinputState,
  });

  static const ControllerState neutral = ControllerState(
    genericState: GenericInputState.neutral,
    xinputState: XInputState.neutral,
  );

  /// Total bytes of [toBytes]: generic state bytes + xinput state bytes.
  static const int bytesLength =
      GenericInputState.bytesLength + XInputState.bytesLength;

  ControllerState copyWith({
    GenericInputState? genericState,
    XInputState? xinputState,
  }) {
    return ControllerState(
      genericState: genericState ?? this.genericState,
      xinputState: xinputState ?? this.xinputState,
    );
  }

  Uint8List toBytes() {
    return (BytesBuilder(copy: false)
          ..add(genericState.toBytes())
          ..add(xinputState.toBytes()))
        .takeBytes();
  }

  /// Create instance from [bytes] produced by [toBytes].
  ///
  /// Throw [RangeError] if received [bytes.lengthInBytes] is not [bytesLength].
  factory ControllerState.fromBytes(Uint8List bytes) {
    if (bytes.lengthInBytes != bytesLength) {
      throw RangeError.value(
        bytes.lengthInBytes,
        "bytes",
        "Received bytes length (${bytes.lengthInBytes} bytes) is not of correct byte length!",
      );
    }

    return ControllerState(
      genericState: GenericInputState.fromUint8List(
        bytes.sublist(0, GenericInputState.bytesLength),
      ),
      xinputState: XInputState.fromUint8List(
        bytes.sublist(GenericInputState.bytesLength),
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ControllerState &&
        other.genericState == genericState &&
        other.xinputState == xinputState;
  }

  @override
  int get hashCode => Object.hash(genericState, xinputState);
}
