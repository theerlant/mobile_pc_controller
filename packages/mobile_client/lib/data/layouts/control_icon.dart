/// Curated catalog of icons a layout or button may reference.
///
/// Icons are presentation, so this catalog lives in the mobile client rather
/// than `core`: the desktop client never renders a layout and therefore has no
/// use for it. The enum itself is pure Dart (no Flutter import); the mapping
/// from a value to an `IconData` lives in the presentation layer.
///
/// The JSON names are part of the layout document and must stay stable even if
/// the underlying icon package renames a glyph.
enum ControlIcon {
  gameController("game_controller"),
  steeringWheel("steering_wheel"),
  joystick("joystick"),
  car("car"),
  flag("flag"),
  flagCheckered("flag_checkered"),
  trophy("trophy"),
  target("target"),
  crosshair("crosshair"),
  fire("fire"),
  lightning("lightning"),
  circle("circle"),
  check("check"),
  close("close"),
  play("play"),
  pause("pause"),
  stop("stop"),
  plus("plus"),
  minus("minus"),
  arrowUp("arrow_up"),
  arrowDown("arrow_down"),
  arrowLeft("arrow_left"),
  arrowRight("arrow_right"),
  caretUp("caret_up"),
  caretDown("caret_down"),
  caretLeft("caret_left"),
  caretRight("caret_right"),
  hand("hand"),
  thumbsUp("thumbs_up"),
  speaker("speaker"),
  microphone("microphone"),
  camera("camera"),
  gear("gear");

  /// Stable name used in layout JSON.
  final String jsonName;

  const ControlIcon(this.jsonName);

  /// Parse an icon from its [jsonName].
  ///
  /// Throws [FormatException] for a non-string, an empty string, or an unknown
  /// name. Unknown icons are rejected on purpose: a layout that references an
  /// icon this build cannot draw is a document error, just like an unknown
  /// button shape.
  static ControlIcon fromJson(Object? raw) {
    if (raw is! String) {
      throw FormatException('"icon" must be a string, got ${raw.runtimeType}.');
    }

    if (raw.isEmpty) {
      throw const FormatException('"icon" must not be empty.');
    }

    for (final icon in values) {
      if (icon.jsonName == raw) return icon;
    }

    throw FormatException(
      'Unknown icon "$raw". Expected one of: '
      '${values.map((icon) => icon.jsonName).join(', ')}.',
    );
  }
}
