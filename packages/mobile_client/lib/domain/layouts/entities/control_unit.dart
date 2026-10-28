import 'package:core/controller_state/control_target.dart';
import 'package:mobile_client/domain/layouts/entities/control_icon.dart';

/// The kind of control a [ControlUnit] represents.
///
/// The wire value is the `type` field in layout JSON.
enum ControlKind {
  analog('analog'),
  steer('steer'),
  pedal('pedal'),
  button('button'),
  dpad('dpad');

  final String jsonName;

  const ControlKind(this.jsonName);

  /// Parse a kind from its JSON name.
  ///
  /// Throws [FormatException] for a non-string or unknown name.
  static ControlKind fromJson(Object? raw) {
    if (raw is! String) {
      throw FormatException('"type" must be a string, got ${raw.runtimeType}.');
    }

    for (final kind in values) {
      if (kind.jsonName == raw) return kind;
    }

    throw FormatException(
      'Unknown control type "$raw". Expected one of: '
      '${values.map((kind) => kind.jsonName).join(', ')}.',
    );
  }
}

/// Shape of a button control.
enum ButtonShape {
  circle('circle'),
  diamond('diamond'),
  hexagon('hexagon'),
  square('square'),
  bean('bean');

  final String jsonName;

  const ButtonShape(this.jsonName);

  /// Parse a shape from its JSON name.
  ///
  /// Throws [FormatException] for a non-string or unknown name.
  static ButtonShape fromJson(Object? raw) {
    if (raw is! String) {
      throw FormatException(
        '"shape" must be a string, got ${raw.runtimeType}.',
      );
    }

    for (final shape in values) {
      if (shape.jsonName == raw) return shape;
    }

    throw FormatException(
      'Unknown button shape "$raw". Expected one of: '
      '${values.map((shape) => shape.jsonName).join(', ')}.',
    );
  }
}

/// A single control placed on a `ControlLayout`.
///
/// * [xOffset] and [yOffset] are the **center** of the control, `0..1` of the
///   safe screen width and height.
/// * [dimension] is the control's footprint as a fraction of the screen
///   **shortest side**, so a square control stays square on any screen.
///
/// Only the normalized ranges are validated; whether a control visually fits
/// inside the screen is the editor's concern.
sealed class ControlUnit {
  /// Stable identity of this control within its layout.
  ///
  /// Used as the widget key and by an editor to address a control.
  final String id;

  /// Screen normalized width and height.
  final double dimension;

  /// Screen normalized x-position.
  final double xOffset;

  /// Screen normalized y-position.
  final double yOffset;

  const ControlUnit({
    required this.id,
    required this.dimension,
    required this.xOffset,
    required this.yOffset,
  }) : assert(id != ""),
       assert(dimension > 0 && dimension <= 1),
       assert(xOffset >= 0 && xOffset <= 1),
       assert(yOffset >= 0 && yOffset <= 1);

  /// Concrete kind of this control.
  ControlKind get kind;

  /// JSON `type` value, derived from [kind] so a subclass cannot disagree
  /// with its own identity.
  String get type => kind.jsonName;

  factory ControlUnit.fromJson(Map<String, dynamic> json) {
    final kind = ControlKind.fromJson(json["type"]);

    return switch (kind) {
      ControlKind.analog => AnalogControlUnit.fromJson(json),
      ControlKind.steer => SteerControlUnit.fromJson(json),
      ControlKind.pedal => PedalControlUnit.fromJson(json),
      ControlKind.button => ButtonControlUnit.fromJson(json),
      ControlKind.dpad => DpadControlUnit.fromJson(json),
    };
  }

  /// Throw [ArgumentError] when this unit cannot be persisted as a document.
  ///
  /// Parsing validates the same rules and reports them as [FormatException]s.
  /// This method guards the authoring path, where the constructor asserts are
  /// unavailable in release builds and an invalid unit would otherwise be
  /// written to disk and rejected on the next load.
  void validate() {
    if (id.isEmpty) {
      throw ArgumentError.value(id, "id", "must not be empty");
    }

    if (!(dimension > 0 && dimension <= 1)) {
      throw ArgumentError.value(dimension, "dimension", "must be in (0, 1]");
    }

    if (!(xOffset >= 0 && xOffset <= 1)) {
      throw ArgumentError.value(xOffset, "xOffset", "must be in [0, 1]");
    }

    if (!(yOffset >= 0 && yOffset <= 1)) {
      throw ArgumentError.value(yOffset, "yOffset", "must be in [0, 1]");
    }
  }

  Map<String, dynamic> toJson();
}

/// A two-axis pad (thumbstick) driving a continuous target per direction.
class AnalogControlUnit extends ControlUnit {
  /// Axis driven by the x direction.
  final ContinuousTarget xTarget;

  /// Axis driven by the y direction.
  final ContinuousTarget yTarget;

  const AnalogControlUnit({
    required super.id,
    required this.xTarget,
    required this.yTarget,
    required super.dimension,
    required super.xOffset,
    required super.yOffset,
  });

  @override
  ControlKind get kind => ControlKind.analog;

  factory AnalogControlUnit.fromJson(Map<String, dynamic> json) {
    return AnalogControlUnit(
      id: _readString(json, "id"),
      xTarget: parseControlTarget<ContinuousTarget>(
        json["x_target"],
        field: "x_target",
      ),
      yTarget: parseControlTarget<ContinuousTarget>(
        json["y_target"],
        field: "y_target",
      ),
      dimension: _readUnitInterval(json, "dimension", exclusiveZero: true),
      xOffset: _readUnitInterval(json, "x_offset"),
      yOffset: _readUnitInterval(json, "y_offset"),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    "id": id,
    "type": type,
    "dimension": dimension,
    "x_offset": xOffset,
    "y_offset": yOffset,
    "x_target": xTarget.toJson(),
    "y_target": yTarget.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is AnalogControlUnit &&
      other.id == id &&
      other.dimension == dimension &&
      other.xOffset == xOffset &&
      other.yOffset == yOffset &&
      other.xTarget == xTarget &&
      other.yTarget == yTarget;

  @override
  int get hashCode =>
      Object.hash(id, dimension, xOffset, yOffset, xTarget, yTarget);
}

/// A draggable steering wheel driving one continuous target.
class SteerControlUnit extends ControlUnit {
  /// Axis driven by the steer control.
  final ContinuousTarget axisTarget;

  /// Maximum steer rotation on one direction in degrees.
  final double maxRotationDegree;

  /// Should the control return to center after release.
  final bool returnToCenter;

  /// Speed of the return to center in degrees per second.
  final double centerDegreePerSecond;

  const SteerControlUnit({
    required super.id,
    required super.dimension,
    required this.maxRotationDegree,
    required this.returnToCenter,
    required this.centerDegreePerSecond,
    required this.axisTarget,
    required super.xOffset,
    required super.yOffset,
  }) : assert(maxRotationDegree > 0),
       assert(centerDegreePerSecond > 0);

  @override
  ControlKind get kind => ControlKind.steer;

  @override
  void validate() {
    super.validate();

    if (!(maxRotationDegree > 0)) {
      throw ArgumentError.value(
        maxRotationDegree,
        "maxRotationDegree",
        "must be > 0",
      );
    }

    if (!(centerDegreePerSecond > 0)) {
      throw ArgumentError.value(
        centerDegreePerSecond,
        "centerDegreePerSecond",
        "must be > 0",
      );
    }
  }

  factory SteerControlUnit.fromJson(Map<String, dynamic> json) {
    return SteerControlUnit(
      id: _readString(json, "id"),
      dimension: _readUnitInterval(json, "dimension", exclusiveZero: true),
      axisTarget: parseControlTarget<ContinuousTarget>(
        json["axis_target"],
        field: "axis_target",
      ),
      maxRotationDegree: _readPositive(json, "max_rotation_degree"),
      returnToCenter: _readBool(json, "return_to_center"),
      centerDegreePerSecond: _readPositive(json, "center_degree_per_second"),
      xOffset: _readUnitInterval(json, "x_offset"),
      yOffset: _readUnitInterval(json, "y_offset"),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    "id": id,
    "type": type,
    "dimension": dimension,
    "x_offset": xOffset,
    "y_offset": yOffset,
    "axis_target": axisTarget.toJson(),
    "max_rotation_degree": maxRotationDegree,
    "return_to_center": returnToCenter,
    "center_degree_per_second": centerDegreePerSecond,
  };

  @override
  bool operator ==(Object other) =>
      other is SteerControlUnit &&
      other.id == id &&
      other.dimension == dimension &&
      other.xOffset == xOffset &&
      other.yOffset == yOffset &&
      other.axisTarget == axisTarget &&
      other.maxRotationDegree == maxRotationDegree &&
      other.returnToCenter == returnToCenter &&
      other.centerDegreePerSecond == centerDegreePerSecond;

  @override
  int get hashCode => Object.hash(
    id,
    dimension,
    xOffset,
    yOffset,
    axisTarget,
    maxRotationDegree,
    returnToCenter,
    centerDegreePerSecond,
  );
}

/// Orientation of a pedal control.
enum PedalOrientation {
  horizontal("hoz"),
  horizontalReversed("hoz_r"),
  vertical("vert"),
  verticalReversed("vert_r");

  /// Stable name used in layout JSON.
  final String jsonName;

  const PedalOrientation(this.jsonName);

  /// Parse an orientation from its [jsonName].
  ///
  /// Throws [FormatException] for a non-string or unknown name.
  static PedalOrientation fromJson(Object? raw) {
    if (raw is! String) {
      throw FormatException(
        '"orientation" must be a string, got ${raw.runtimeType}.',
      );
    }

    for (final orientation in values) {
      if (orientation.jsonName == raw) return orientation;
    }

    throw FormatException(
      'Unknown pedal orientation "$raw". Expected one of: '
      '${values.map((orientation) => orientation.jsonName).join(', ')}.',
    );
  }
}

/// A one-axis pedal driving a continuous target.
class PedalControlUnit extends ControlUnit {
  /// Screen normalized length of the pedal, along its orientation.
  final double length;

  /// Orientation of the pedal.
  final PedalOrientation orientation;

  /// Axis driven by the pedal.
  final ContinuousTarget axisTarget;

  /// Whether the pedal returns to rest after release.
  ///
  /// Value inversion (rest at 0 vs. rest at 1) belongs to
  /// [ContinuousTarget.inverted], not to the orientation.
  final bool returnToCenter;

  const PedalControlUnit({
    required super.id,
    required super.dimension,
    required this.length,
    required this.axisTarget,
    required this.orientation,
    this.returnToCenter = true,
    required super.xOffset,
    required super.yOffset,
  }) : assert(length > 0 && length <= 1);

  @override
  ControlKind get kind => ControlKind.pedal;

  @override
  void validate() {
    super.validate();

    if (!(length > 0 && length <= 1)) {
      throw ArgumentError.value(length, "length", "must be in (0, 1]");
    }
  }

  factory PedalControlUnit.fromJson(Map<String, dynamic> json) {
    return PedalControlUnit(
      id: _readString(json, "id"),
      dimension: _readUnitInterval(json, "dimension", exclusiveZero: true),
      length: _readUnitInterval(json, "length", exclusiveZero: true),
      axisTarget: parseControlTarget<ContinuousTarget>(
        json["axis_target"],
        field: "axis_target",
      ),
      orientation: PedalOrientation.fromJson(json["orientation"]),
      returnToCenter: _readBool(json, "return_to_center", fallback: true),
      xOffset: _readUnitInterval(json, "x_offset"),
      yOffset: _readUnitInterval(json, "y_offset"),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    "id": id,
    "type": type,
    "dimension": dimension,
    "x_offset": xOffset,
    "y_offset": yOffset,
    "length": length,
    "axis_target": axisTarget.toJson(),
    "orientation": orientation.jsonName,
    "return_to_center": returnToCenter,
  };

  @override
  bool operator ==(Object other) =>
      other is PedalControlUnit &&
      other.id == id &&
      other.dimension == dimension &&
      other.xOffset == xOffset &&
      other.yOffset == yOffset &&
      other.length == length &&
      other.axisTarget == axisTarget &&
      other.orientation == orientation &&
      other.returnToCenter == returnToCenter;

  @override
  int get hashCode => Object.hash(
    id,
    dimension,
    xOffset,
    yOffset,
    length,
    axisTarget,
    orientation,
    returnToCenter,
  );
}

/// A pressable button driving one virtual button.
class ButtonControlUnit extends ControlUnit {
  /// Rotation of the button icon in degrees, does not affect the child.
  final double rotation;

  /// Virtual button driven by this control.
  final ButtonTarget targetButton;

  /// Whether the button is tap to toggle or not.
  final bool toggleMode;

  /// Shape of the button face.
  final ButtonShape shape;

  /// Text to display in the button. Can be omitted.
  final String? textChild;

  /// Built in icon to display in the button. Can be omitted.
  final ControlIcon? iconChild;

  const ButtonControlUnit({
    required super.id,
    required super.dimension,
    required this.rotation,
    required this.targetButton,
    required this.toggleMode,
    this.shape = ButtonShape.circle,
    this.textChild,
    this.iconChild,
    required super.xOffset,
    required super.yOffset,
  });

  @override
  ControlKind get kind => ControlKind.button;

  @override
  void validate() {
    super.validate();

    if (!rotation.isFinite) {
      throw ArgumentError.value(rotation, "rotation", "must be finite");
    }

    // An empty label cannot be parsed back: `text_child` is rejected when it is
    // blank, so "no label" has to be null.
    if (textChild != null && textChild!.trim().isEmpty) {
      throw ArgumentError.value(
        textChild,
        "textChild",
        "must be null or a non-blank string",
      );
    }
  }

  factory ButtonControlUnit.fromJson(Map<String, dynamic> json) {
    return ButtonControlUnit(
      id: _readString(json, "id"),
      dimension: _readUnitInterval(json, "dimension", exclusiveZero: true),
      rotation: _readDouble(json, "rotation"),
      targetButton: parseControlTarget<ButtonTarget>(
        json["target_button"],
        field: "target_button",
      ),
      toggleMode: _readBool(json, "toggle_mode"),
      shape: json["shape"] == null
          ? ButtonShape.circle
          : ButtonShape.fromJson(json["shape"]),
      xOffset: _readUnitInterval(json, "x_offset"),
      yOffset: _readUnitInterval(json, "y_offset"),
      textChild: _readOptionalString(json, "text_child"),
      iconChild: json["icon_child"] == null
          ? null
          : ControlIcon.fromJson(json["icon_child"]),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    "id": id,
    "type": type,
    "dimension": dimension,
    "x_offset": xOffset,
    "y_offset": yOffset,
    "rotation": rotation,
    "target_button": targetButton.toJson(),
    "toggle_mode": toggleMode,
    "shape": shape.jsonName,
    if (textChild != null) "text_child": textChild,
    if (iconChild case final iconChild?) "icon_child": iconChild.jsonName,
  };

  @override
  bool operator ==(Object other) =>
      other is ButtonControlUnit &&
      other.id == id &&
      other.dimension == dimension &&
      other.xOffset == xOffset &&
      other.yOffset == yOffset &&
      other.rotation == rotation &&
      other.targetButton == targetButton &&
      other.toggleMode == toggleMode &&
      other.shape == shape &&
      other.textChild == textChild &&
      other.iconChild == iconChild;

  @override
  int get hashCode => Object.hash(
    id,
    dimension,
    xOffset,
    yOffset,
    rotation,
    targetButton,
    toggleMode,
    shape,
    textChild,
    iconChild,
  );
}

/// A four-direction dpad.
class DpadControlUnit extends ControlUnit {
  final DpadTarget target;

  const DpadControlUnit({
    required super.id,
    required super.dimension,
    required this.target,
    required super.xOffset,
    required super.yOffset,
  });

  @override
  ControlKind get kind => ControlKind.dpad;

  factory DpadControlUnit.fromJson(Map<String, dynamic> json) {
    return DpadControlUnit(
      id: _readString(json, "id"),
      dimension: _readUnitInterval(json, "dimension", exclusiveZero: true),
      target: parseControlTarget<DpadTarget>(json["target"], field: "target"),
      xOffset: _readUnitInterval(json, "x_offset"),
      yOffset: _readUnitInterval(json, "y_offset"),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    "id": id,
    "type": type,
    "dimension": dimension,
    "x_offset": xOffset,
    "y_offset": yOffset,
    "target": target.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is DpadControlUnit &&
      other.id == id &&
      other.dimension == dimension &&
      other.xOffset == xOffset &&
      other.yOffset == yOffset &&
      other.target == target;

  @override
  int get hashCode => Object.hash(id, dimension, xOffset, yOffset, target);
}

String _readString(Map<String, dynamic> json, String field) {
  final value = _readOptionalString(json, field);

  if (value == null) {
    throw FormatException('"$field" is required.');
  }

  return value;
}

String? _readOptionalString(Map<String, dynamic> json, String field) {
  final raw = json[field];
  if (raw == null) return null;

  if (raw is! String) {
    throw FormatException('"$field" must be a string, got ${raw.runtimeType}.');
  }

  if (raw.trim().isEmpty) {
    throw FormatException('"$field" must not be blank.');
  }

  return raw;
}

bool _readBool(Map<String, dynamic> json, String field, {bool? fallback}) {
  final raw = json[field];

  if (raw == null) {
    if (fallback != null) return fallback;
    throw FormatException('"$field" is required.');
  }

  if (raw is! bool) {
    throw FormatException('"$field" must be a bool, got ${raw.runtimeType}.');
  }

  return raw;
}

double _readDouble(Map<String, dynamic> json, String field) {
  final raw = json[field];

  if (raw is! num) {
    throw FormatException('"$field" must be a number, got ${raw.runtimeType}.');
  }

  final value = raw.toDouble();
  if (!value.isFinite) {
    throw FormatException('"$field" must be finite, got $value.');
  }

  return value;
}

double _readPositive(Map<String, dynamic> json, String field) {
  final value = _readDouble(json, field);

  if (value <= 0) {
    throw FormatException('"$field" must be > 0, got $value.');
  }

  return value;
}

/// Read a value in `[0, 1]`, or `(0, 1]` when [exclusiveZero] is set.
double _readUnitInterval(
  Map<String, dynamic> json,
  String field, {
  bool exclusiveZero = false,
}) {
  final value = _readDouble(json, field);
  final valid = exclusiveZero
      ? value > 0 && value <= 1
      : value >= 0 && value <= 1;

  if (!valid) {
    throw FormatException(
      '"$field" must be in ${exclusiveZero ? "(0, 1]" : "[0, 1]"}, '
      'got $value.',
    );
  }

  return value;
}
