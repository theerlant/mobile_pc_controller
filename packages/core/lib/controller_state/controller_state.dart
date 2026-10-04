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

  ControllerState copyWith({
    GenericInputState? genericState,
    XInputState? xinputState,
  }) {
    return ControllerState(
      genericState: genericState ?? this.genericState,
      xinputState: xinputState ?? this.xinputState,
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
