/// Axis of the generic (vJoy-style) virtual device.
///
/// Matches the six axis fields of `GenericInputState`.
enum GenericAxis { x, y, z, rx, ry, rz }

/// Which XInput thumbstick a target drives.
enum XInputThumbstick { left, right }

/// Which axis of an XInput thumbstick a target drives.
enum ThumbstickAxis { x, y }

/// Which XInput trigger a target drives.
enum XInputTrigger { left, right }

/// XInput button flags, keyed by their protocol bitmask.
///
/// The four dpad directions are buttons in XInput, so they are part of this
/// enum: a single button control may legitimately target, for example,
/// `dpad_up`.
enum XInputButton {
  dpadUp(0x0001, 'dpad_up'),
  dpadDown(0x0002, 'dpad_down'),
  dpadLeft(0x0004, 'dpad_left'),
  dpadRight(0x0008, 'dpad_right'),
  start(0x0010, 'start'),
  back(0x0020, 'back'),
  leftThumb(0x0040, 'left_thumb'),
  rightThumb(0x0080, 'right_thumb'),
  leftShoulder(0x0100, 'left_shoulder'),
  rightShoulder(0x0200, 'right_shoulder'),
  guide(0x0400, 'guide'),
  a(0x1000, 'a'),
  b(0x2000, 'b'),
  x(0x4000, 'x'),
  y(0x8000, 'y');

  /// Bitmask used by `XInputState.buttons`.
  final int mask;

  /// Stable name used in layout JSON.
  final String jsonName;

  const XInputButton(this.mask, this.jsonName);

  /// Parse a button from its [jsonName].
  ///
  /// Throws [FormatException] for a non-string or unknown name.
  static XInputButton fromJsonName(Object? raw) {
    if (raw is! String) {
      throw FormatException(
        '"button" must be a string, got ${raw.runtimeType}.',
      );
    }

    for (final button in values) {
      if (button.jsonName == raw) return button;
    }

    throw FormatException(
      'Unknown button "$raw". Expected one of: '
      '${values.map((button) => button.jsonName).join(', ')}.',
    );
  }
}

/// Value domain a continuous target expects.
enum TargetRange {
  /// `-1..1`, centered at `0` (axes and thumbsticks).
  bipolar,

  /// `0..1` (triggers).
  unipolar,
}

/// Something a control can drive on the virtual controller.
///
/// This is the typed replacement for the free-form target strings in a layout:
/// parse once at load time and the binder never has to interpret a string.
sealed class ControlTarget {
  const ControlTarget();

  /// Parse a target from its JSON representation.
  ///
  /// [json] is typed `Object?` so callers can pass a value read from a parent
  /// map and get a field-level [FormatException] instead of a `TypeError`.
  factory ControlTarget.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw FormatException(
        'Control target must be an object, got ${json.runtimeType}.',
      );
    }

    final kind = json['kind'];
    if (kind is! String) {
      throw FormatException(
        'Control target is missing a string "kind", got ${kind.runtimeType}.',
      );
    }

    return switch (kind) {
      GenericAxisTarget.kind => GenericAxisTarget.fromJson(json),
      GenericButtonTarget.kind => GenericButtonTarget.fromJson(json),
      GenericDpadTarget.kind => GenericDpadTarget.fromJson(json),
      XInputThumbTarget.kind => XInputThumbTarget.fromJson(json),
      XInputTriggerTarget.kind => XInputTriggerTarget.fromJson(json),
      XInputButtonTarget.kind => XInputButtonTarget.fromJson(json),
      XInputDpadTarget.kind => XInputDpadTarget.fromJson(json),
      _ => throw FormatException(
        'Unknown control target kind "$kind". Expected one of: '
        '${_targetKinds.join(', ')}.',
      ),
    };
  }

  Map<String, dynamic> toJson();
}

const _targetKinds = [
  GenericAxisTarget.kind,
  GenericButtonTarget.kind,
  GenericDpadTarget.kind,
  XInputThumbTarget.kind,
  XInputTriggerTarget.kind,
  XInputButtonTarget.kind,
  XInputDpadTarget.kind,
];

/// A target that accepts a normalized continuous value.
sealed class ContinuousTarget extends ControlTarget implements PressTarget {
  const ContinuousTarget({this.inverted = false});

  /// Whether the incoming value is negated before it is applied.
  final bool inverted;

  /// Value domain expected by this target.
  TargetRange get range;
}

/// A target that a press/release control can drive with a binary state.
///
/// [ButtonTarget]s are written directly. [ContinuousTarget]s (generic axes,
/// thumbstick axes and triggers) get full deflection (`1.0`) while pressed and
/// their resting value (`0.0`) when released; inversion still applies, so an
/// inverted axis is driven to `-1.0`.
sealed class PressTarget implements ControlTarget {
  const PressTarget();
}

/// A target that accepts a boolean press state.
sealed class ButtonTarget extends ControlTarget implements PressTarget {
  const ButtonTarget();
}

/// A target that accepts a dpad state.
sealed class DpadTarget extends ControlTarget {
  const DpadTarget();
}

/// Drives one axis of the generic (vJoy-style) device.
final class GenericAxisTarget extends ContinuousTarget {
  static const kind = 'generic_axis';

  final GenericAxis axis;

  const GenericAxisTarget(this.axis, {super.inverted});

  factory GenericAxisTarget.fromJson(Map<String, dynamic> json) {
    return GenericAxisTarget(
      _readEnum(json['axis'], GenericAxis.values, 'axis'),
      inverted: _readInverted(json),
    );
  }

  @override
  TargetRange get range => TargetRange.bipolar;

  @override
  Map<String, dynamic> toJson() => {
    'kind': kind,
    'axis': axis.name,
    'inverted': inverted,
  };

  @override
  bool operator ==(Object other) =>
      other is GenericAxisTarget &&
      other.axis == axis &&
      other.inverted == inverted;

  @override
  int get hashCode => Object.hash(axis, inverted);
}

/// Drives one of the 32 generic (vJoy-style) buttons.
final class GenericButtonTarget extends ButtonTarget {
  static const kind = 'generic_button';

  static const minIndex = 0;
  static const maxIndex = 31;

  /// Zero-based button index, matching `ControllerStateNotifier`.
  final int index;

  const GenericButtonTarget(this.index)
    : assert(
        index >= minIndex && index <= maxIndex,
        'index must be between $minIndex and $maxIndex',
      );

  factory GenericButtonTarget.fromJson(Map<String, dynamic> json) {
    return GenericButtonTarget(
      _readInt(json, 'index', min: minIndex, max: maxIndex),
    );
  }

  @override
  Map<String, dynamic> toJson() => {'kind': kind, 'index': index};

  @override
  bool operator ==(Object other) =>
      other is GenericButtonTarget && other.index == index;

  @override
  int get hashCode => Object.hash(kind, index);
}

/// Drives the continuous dpad (POV hat) of the generic device.
final class GenericDpadTarget extends DpadTarget {
  static const kind = 'generic_dpad';

  const GenericDpadTarget();

  factory GenericDpadTarget.fromJson(Map<String, dynamic> json) {
    return const GenericDpadTarget();
  }

  @override
  Map<String, dynamic> toJson() => {'kind': kind};

  @override
  bool operator ==(Object other) => other is GenericDpadTarget;

  @override
  int get hashCode => kind.hashCode;
}

/// Drives one axis of an XInput thumbstick.
final class XInputThumbTarget extends ContinuousTarget {
  static const kind = 'xinput_thumb';

  final XInputThumbstick stick;
  final ThumbstickAxis axis;

  const XInputThumbTarget(this.stick, this.axis, {super.inverted});

  factory XInputThumbTarget.fromJson(Map<String, dynamic> json) {
    return XInputThumbTarget(
      _readEnum(json['stick'], XInputThumbstick.values, 'stick'),
      _readEnum(json['axis'], ThumbstickAxis.values, 'axis'),
      inverted: _readInverted(json),
    );
  }

  @override
  TargetRange get range => TargetRange.bipolar;

  @override
  Map<String, dynamic> toJson() => {
    'kind': kind,
    'stick': stick.name,
    'axis': axis.name,
    'inverted': inverted,
  };

  @override
  bool operator ==(Object other) =>
      other is XInputThumbTarget &&
      other.stick == stick &&
      other.axis == axis &&
      other.inverted == inverted;

  @override
  int get hashCode => Object.hash(stick, axis, inverted);
}

/// Drives one XInput trigger.
final class XInputTriggerTarget extends ContinuousTarget
    implements PressTarget {
  static const kind = 'xinput_trigger';

  final XInputTrigger trigger;

  const XInputTriggerTarget(this.trigger, {super.inverted});

  factory XInputTriggerTarget.fromJson(Map<String, dynamic> json) {
    return XInputTriggerTarget(
      _readEnum(json['trigger'], XInputTrigger.values, 'trigger'),
      inverted: _readInverted(json),
    );
  }

  @override
  TargetRange get range => TargetRange.unipolar;

  @override
  Map<String, dynamic> toJson() => {
    'kind': kind,
    'trigger': trigger.name,
    'inverted': inverted,
  };

  @override
  bool operator ==(Object other) =>
      other is XInputTriggerTarget &&
      other.trigger == trigger &&
      other.inverted == inverted;

  @override
  int get hashCode => Object.hash(trigger, inverted);
}

/// Drives one XInput button.
final class XInputButtonTarget extends ButtonTarget {
  static const kind = 'xinput_button';

  final XInputButton button;

  const XInputButtonTarget(this.button);

  factory XInputButtonTarget.fromJson(Map<String, dynamic> json) {
    return XInputButtonTarget(XInputButton.fromJsonName(json['button']));
  }

  @override
  Map<String, dynamic> toJson() => {'kind': kind, 'button': button.jsonName};

  @override
  bool operator ==(Object other) =>
      other is XInputButtonTarget && other.button == button;

  @override
  int get hashCode => Object.hash(kind, button);
}

/// Drives the four-direction dpad of the XInput device.
final class XInputDpadTarget extends DpadTarget {
  static const kind = 'xinput_dpad';

  const XInputDpadTarget();

  factory XInputDpadTarget.fromJson(Map<String, dynamic> json) {
    return const XInputDpadTarget();
  }

  @override
  Map<String, dynamic> toJson() => {'kind': kind};

  @override
  bool operator ==(Object other) => other is XInputDpadTarget;

  @override
  int get hashCode => kind.hashCode;
}

/// Parse [value] and require the result to be a [T].
///
/// Use this in a control unit to reject targets of the wrong family, e.g. a
/// button unit pointed at an axis target.
T parseControlTarget<T extends ControlTarget>(
  Object? value, {
  required String field,
}) {
  final target = ControlTarget.fromJson(value);

  if (target is! T) {
    throw FormatException(
      '"$field" is a "${target.toJson()['kind']}" target, '
      'which cannot drive this control.',
    );
  }

  return target;
}

T _readEnum<T extends Enum>(Object? raw, List<T> values, String field) {
  if (raw is! String) {
    throw FormatException('"$field" must be a string, got ${raw.runtimeType}.');
  }

  for (final value in values) {
    if (value.name == raw) return value;
  }

  throw FormatException(
    'Unknown $field "$raw". Expected one of: '
    '${values.map((value) => value.name).join(', ')}.',
  );
}

bool _readInverted(Map<String, dynamic> json) {
  final raw = json['inverted'];
  if (raw == null) return false;

  if (raw is! bool) {
    throw FormatException('"inverted" must be a bool, got ${raw.runtimeType}.');
  }

  return raw;
}

int _readInt(
  Map<String, dynamic> json,
  String field, {
  required int min,
  required int max,
}) {
  final raw = json[field];
  if (raw is! int) {
    throw FormatException('"$field" must be an int, got ${raw.runtimeType}.');
  }

  if (raw < min || raw > max) {
    throw FormatException('"$field" must be between $min and $max, got $raw.');
  }

  return raw;
}
