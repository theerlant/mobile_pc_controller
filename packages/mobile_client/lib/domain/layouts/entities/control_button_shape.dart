/// Shape of a button control.
enum ControlButtonShape {
  circle('circle', "assets/controls/button_circle.png"),
  diamond('diamond', "assets/controls/button_diamond.png"),
  hexagon('hexagon', "assets/controls/button_hexagon.png"),
  square('square', "assets/controls/button_square.png"),
  bean('bean', "assets/controls/button_bean.png");

  final String jsonName;
  final String assetPath;

  const ControlButtonShape(this.jsonName, this.assetPath);

  /// Parse a shape from its JSON name.
  ///
  /// Throws [FormatException] for a non-string or unknown name.
  static ControlButtonShape fromJson(Object? raw) {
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
