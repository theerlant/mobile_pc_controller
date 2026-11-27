import 'package:core/controller_state/control_target.dart';
import 'package:mobile_client/domain/layouts/entities/control_icon.dart';

import 'control_button_shape.dart';

/// The kind of control a [ControlUnit] represents.
///
/// The wire value is the `type` field in layout JSON.
enum ControlKind {
  analog('analog'),
  steer('steer'),
  pedal('pedal'),
  button('button'),
  dpad('dpad'),
  buttonGroup('button_group');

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

/// Point on a control that [ControlUnit.xOffset] or [ControlUnit.yOffset]
/// positions along that axis.
enum ControlAnchor {
  start("start"),
  center("middle"),
  end("end");

  /// Stable name used in layout JSON.
  final String jsonName;

  const ControlAnchor(this.jsonName);

  /// Fraction of the control's size that [ControlUnit.xOffset] or
  /// [ControlUnit.yOffset] addresses along this axis (0.0 for start, 1.0 for end).
  double get factor => switch (this) {
    start => -1.0,
    center => 0,
    end => 1.0,
  };

  /// Parse an anchor from its [jsonName].
  ///
  /// Throws [FormatException] for a non-string or unknown name.
  static ControlAnchor fromJson(Object? raw, {String field = 'anchor'}) {
    if (raw is! String) {
      throw FormatException(
        '"$field" must be a string, got ${raw.runtimeType}.',
      );
    }

    for (final anchor in values) {
      if (anchor.jsonName == raw) return anchor;
    }

    throw FormatException(
      'Unknown $field "$raw". Expected one of: '
      '${values.map((anchor) => anchor.jsonName).join(', ')}.',
    );
  }
}

typedef ControlAnchorX = ControlAnchor;
typedef ControlAnchorY = ControlAnchor;

/// A single control placed on a `ControlLayout`.
///
/// * [xOffset] and [yOffset] position [xAnchor] and [yAnchor] on the safe
///   screen, `0..1` of the width and height. For example, with
///   [ControlAnchor.end] for [xAnchor], the control's right edge sits at
///   `xOffset`.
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

  /// Point on the control's horizontal axis that [xOffset] positions.
  ///
  /// Defaults to [ControlAnchor.start].
  final ControlAnchor xAnchor;

  /// Point on the control's vertical axis that [yOffset] positions.
  ///
  /// Defaults to [ControlAnchor.start].
  final ControlAnchor yAnchor;

  const ControlUnit({
    required this.id,
    required this.dimension,
    required this.xOffset,
    required this.yOffset,
    this.xAnchor = ControlAnchor.start,
    this.yAnchor = ControlAnchor.start,
  }) : assert(id != ""),
       assert(dimension > 0 && dimension <= 1),
       assert(xOffset >= -1 && xOffset <= 1),
       assert(yOffset >= -1 && yOffset <= 1);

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
      ControlKind.buttonGroup => ButtonGroupControlUnit.fromJson(json),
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

    if (!(xOffset >= -1 && xOffset <= 1)) {
      throw ArgumentError.value(xOffset, "xOffset", "must be in [-1, 1]");
    }

    if (!(yOffset >= -1 && yOffset <= 1)) {
      throw ArgumentError.value(yOffset, "yOffset", "must be in [-1, 1]");
    }

    /// Anchor specific errors
    if (xAnchor == .end && xOffset > 0) {
      throw ArgumentError.value(
        xOffset,
        "xOffset",
        "when xAnchor is [end], xOffset cannot be higher than 0",
      );
    }

    if (xAnchor == .start && xOffset < 0) {
      throw ArgumentError.value(
        xOffset,
        "xOffset",
        "when xAnchor is [start], xOffset cannot be lower than 0",
      );
    }

    if (yAnchor == .end && yOffset > 0) {
      throw ArgumentError.value(
        yOffset,
        "yOffset",
        "when yAnchor is [end], yOffset cannot be higher than 0",
      );
    }

    if (yAnchor == .start && yOffset < 0) {
      throw ArgumentError.value(
        yOffset,
        "yOffset",
        "when yAnchor is [start], yOffset cannot be lower than 0",
      );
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
    super.xAnchor,
    super.yAnchor,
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
      xAnchor: _readAnchor(json, "x_anchor"),
      yAnchor: _readAnchor(json, "y_anchor"),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    "id": id,
    "type": type,
    "dimension": dimension,
    "x_offset": xOffset,
    "y_offset": yOffset,
    "x_anchor": xAnchor.jsonName,
    "y_anchor": yAnchor.jsonName,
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
      other.xAnchor == xAnchor &&
      other.yAnchor == yAnchor &&
      other.xTarget == xTarget &&
      other.yTarget == yTarget;

  @override
  int get hashCode => Object.hash(
    id,
    dimension,
    xOffset,
    yOffset,
    xAnchor,
    yAnchor,
    xTarget,
    yTarget,
  );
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
    super.xAnchor,
    super.yAnchor,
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
      xAnchor: _readAnchor(json, "x_anchor"),
      yAnchor: _readAnchor(json, "y_anchor"),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    "id": id,
    "type": type,
    "dimension": dimension,
    "x_offset": xOffset,
    "y_offset": yOffset,
    "x_anchor": xAnchor.jsonName,
    "y_anchor": yAnchor.jsonName,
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
      other.xAnchor == xAnchor &&
      other.yAnchor == yAnchor &&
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
    xAnchor,
    yAnchor,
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
    super.xAnchor,
    super.yAnchor,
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
      xAnchor: _readAnchor(json, "x_anchor"),
      yAnchor: _readAnchor(json, "y_anchor"),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    "id": id,
    "type": type,
    "dimension": dimension,
    "x_offset": xOffset,
    "y_offset": yOffset,
    "x_anchor": xAnchor.jsonName,
    "y_anchor": yAnchor.jsonName,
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
      other.xAnchor == xAnchor &&
      other.yAnchor == yAnchor &&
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
    xAnchor,
    yAnchor,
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

  /// Virtual button or continuous axis driven by this control.
  ///
  /// Continuous targets (generic axes, thumbstick axes and triggers) are driven
  /// to full deflection (`1.0`, or `-1.0` when inverted) while pressed and to
  /// their resting value (`0.0`) when released.
  final PressTarget targetButton;

  /// Whether the button is tap to toggle or not.
  final bool toggleMode;

  /// Shape of the button face.
  final ControlButtonShape shape;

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
    this.shape = ControlButtonShape.circle,
    this.textChild,
    this.iconChild,
    required super.xOffset,
    required super.yOffset,
    super.xAnchor,
    super.yAnchor,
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
      targetButton: parseControlTarget<PressTarget>(
        json["target_button"],
        field: "target_button",
      ),
      toggleMode: _readBool(json, "toggle_mode"),
      shape: json["shape"] == null
          ? ControlButtonShape.circle
          : ControlButtonShape.fromJson(json["shape"]),
      xOffset: _readUnitInterval(json, "x_offset"),
      yOffset: _readUnitInterval(json, "y_offset"),
      xAnchor: _readAnchor(json, "x_anchor"),
      yAnchor: _readAnchor(json, "y_anchor"),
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
    "x_anchor": xAnchor.jsonName,
    "y_anchor": yAnchor.jsonName,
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
      other.xAnchor == xAnchor &&
      other.yAnchor == yAnchor &&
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
    xAnchor,
    yAnchor,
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
    super.xAnchor,
    super.yAnchor,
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
      xAnchor: _readAnchor(json, "x_anchor"),
      yAnchor: _readAnchor(json, "y_anchor"),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    "id": id,
    "type": type,
    "dimension": dimension,
    "x_offset": xOffset,
    "y_offset": yOffset,
    "x_anchor": xAnchor.jsonName,
    "y_anchor": yAnchor.jsonName,
    "target": target.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is DpadControlUnit &&
      other.id == id &&
      other.dimension == dimension &&
      other.xOffset == xOffset &&
      other.yOffset == yOffset &&
      other.xAnchor == xAnchor &&
      other.yAnchor == yAnchor &&
      other.target == target;

  @override
  int get hashCode =>
      Object.hash(id, dimension, xOffset, yOffset, xAnchor, yAnchor, target);
}

/// A single button inside a [ButtonGroupControlUnit].
///
/// The group owns placement and size, so this unit only carries the button's
/// target and face configuration.
class ButtonGroupButtonUnit {
  /// Virtual button or continuous axis driven by this button.
  final PressTarget targetButton;

  /// Text to display in the button. Can be omitted.
  final String? textChild;

  /// Built in icon to display in the button. Can be omitted.
  final ControlIcon? iconChild;

  const ButtonGroupButtonUnit({
    required this.targetButton,
    this.textChild,
    this.iconChild,
  });

  void validate() {
    if (textChild != null && textChild!.trim().isEmpty) {
      throw ArgumentError.value(
        textChild,
        "textChild",
        "must be null or a non-blank string",
      );
    }
  }

  factory ButtonGroupButtonUnit.fromJson(Map<String, dynamic> json) {
    return ButtonGroupButtonUnit(
      targetButton: parseControlTarget<PressTarget>(
        json["target_button"],
        field: "target_button",
      ),
      textChild: _readOptionalString(json, "text_child"),
      iconChild: json["icon_child"] == null
          ? null
          : ControlIcon.fromJson(json["icon_child"]),
    );
  }

  Map<String, dynamic> toJson() => {
    "target_button": targetButton.toJson(),
    if (textChild != null) "text_child": textChild,
    if (iconChild case final iconChild?) "icon_child": iconChild.jsonName,
  };

  @override
  bool operator ==(Object other) =>
      other is ButtonGroupButtonUnit &&
      other.targetButton == targetButton &&
      other.textChild == textChild &&
      other.iconChild == iconChild;

  @override
  int get hashCode => Object.hash(targetButton, textChild, iconChild);
}

/// A group of up to 4 buttons arranged by count.
///
/// The group's [dimension] is the footprint of the whole group, like
/// [DpadControlUnit]. The group decides each button's size and position.
///
/// - 1 button: centered, like a standard button.
/// - 2 buttons: horizontal.
/// - 3 buttons: the third on top, the first two on the bottom.
/// - 4 buttons: diamond layout (top, right, bottom, left).
class ButtonGroupControlUnit extends ControlUnit {
  /// Buttons in the group, in placement order.
  final List<ButtonGroupButtonUnit> buttons;

  /// Whether the buttons are tap to toggle or not.
  final bool toggleMode;

  /// Shape of every button face in the group.
  final ControlButtonShape shape;

  const ButtonGroupControlUnit({
    required super.id,
    required super.dimension,
    required this.buttons,
    required this.toggleMode,
    this.shape = ControlButtonShape.circle,
    required super.xOffset,
    required super.yOffset,
    super.xAnchor,
    super.yAnchor,
  });

  @override
  ControlKind get kind => ControlKind.buttonGroup;

  @override
  void validate() {
    super.validate();

    if (buttons.isEmpty || buttons.length > 4) {
      throw ArgumentError.value(
        buttons.length,
        "buttons",
        "must contain between 1 and 4 buttons",
      );
    }

    for (final button in buttons) {
      button.validate();
    }
  }

  factory ButtonGroupControlUnit.fromJson(Map<String, dynamic> json) {
    final rawButtons = json["buttons"];
    if (rawButtons is! List) {
      throw FormatException(
        '"buttons" must be a list, got ${rawButtons.runtimeType}.',
      );
    }
    if (rawButtons.isEmpty || rawButtons.length > 4) {
      throw FormatException(
        '"buttons" must contain between 1 and 4 items, got ${rawButtons.length}.',
      );
    }

    final buttons = rawButtons
        .map((raw) {
          if (raw is! Map<String, dynamic>) {
            throw FormatException(
              'Each button in "buttons" must be an object, got ${raw.runtimeType}.',
            );
          }
          return ButtonGroupButtonUnit.fromJson(raw);
        })
        .toList(growable: false);

    return ButtonGroupControlUnit(
      id: _readString(json, "id"),
      dimension: _readUnitInterval(json, "dimension", exclusiveZero: true),
      buttons: buttons,
      toggleMode: _readBool(json, "toggle_mode"),
      shape: json["shape"] == null
          ? ControlButtonShape.circle
          : ControlButtonShape.fromJson(json["shape"]),
      xOffset: _readUnitInterval(json, "x_offset"),
      yOffset: _readUnitInterval(json, "y_offset"),
      xAnchor: _readAnchor(json, "x_anchor"),
      yAnchor: _readAnchor(json, "y_anchor"),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    "id": id,
    "type": type,
    "dimension": dimension,
    "x_offset": xOffset,
    "y_offset": yOffset,
    "x_anchor": xAnchor.jsonName,
    "y_anchor": yAnchor.jsonName,
    "buttons": buttons.map((button) => button.toJson()).toList(growable: false),
    "toggle_mode": toggleMode,
    "shape": shape.jsonName,
  };

  @override
  bool operator ==(Object other) =>
      other is ButtonGroupControlUnit &&
      other.id == id &&
      other.dimension == dimension &&
      other.xOffset == xOffset &&
      other.yOffset == yOffset &&
      other.xAnchor == xAnchor &&
      other.yAnchor == yAnchor &&
      other.toggleMode == toggleMode &&
      other.shape == shape &&
      _listEquals(other.buttons, buttons);

  @override
  int get hashCode => Object.hash(
    id,
    dimension,
    xOffset,
    yOffset,
    xAnchor,
    yAnchor,
    toggleMode,
    shape,
    Object.hashAll(buttons),
  );
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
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

/// Read the optional anchor, defaulting to [fallback] ([ControlAnchor.start]).
ControlAnchor _readAnchor(
  Map<String, dynamic> json,
  String field, {
  ControlAnchor fallback = ControlAnchor.start,
}) {
  final raw = json[field];

  if (raw == null) return fallback;

  return ControlAnchor.fromJson(raw, field: field);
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
