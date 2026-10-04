import 'package:core/controller_state/controller_state.dart';

extension ControllerStateGenericHelper on ControllerState {
  /// Get Generic Input button state at [index]. Accepted value are 0 to 31.
  ///
  /// throw [RangeError] if [index] is out of the accepted range.
  bool getGenericButtonState(int index) {
    if (index < 0 || index > 31) {
      throw RangeError.range(
        index,
        0,
        31,
        "The requested index $index is invalid. Expected range is 0-31",
      );
    }

    return ((genericState.buttons >>> index) & 1) != 0;
  }
}
