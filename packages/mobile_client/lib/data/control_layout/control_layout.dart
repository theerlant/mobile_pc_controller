import 'dart:convert';

import 'package:mobile_client/data/control_layout/control_exception.dart';
import 'package:mobile_client/data/control_layout/control_icon.dart';
import 'package:mobile_client/data/control_layout/control_unit.dart';

/// Authoring canvas a layout's normalized control geometry refers to.
///
/// Controls store positions and sizes as fractions, so the canvas is only used
/// to recover the intended aspect ratio (and to give an editor a coordinate
/// space). Changing the canvas therefore rescales the layout without changing
/// any control.
class ControlCanvas {
  static const defaultWidth = 1920.0;
  static const defaultHeight = 1080.0;

  final double width;
  final double height;

  const ControlCanvas({this.width = defaultWidth, this.height = defaultHeight})
    : assert(width > 0),
      assert(height > 0);

  /// Width divided by height.
  double get aspectRatio => width / height;

  /// Parse a canvas from its JSON representation.
  ///
  /// A missing canvas falls back to [defaultWidth] x [defaultHeight]; a
  /// present canvas must be an object with positive `width` and `height`.
  factory ControlCanvas.fromJson(Object? json) {
    if (json == null) return const ControlCanvas();

    if (json is! Map<String, dynamic>) {
      throw FormatException(
        '"canvas" must be an object, got ${json.runtimeType}.',
      );
    }

    return ControlCanvas(
      width: _readPositive(json, "width", fallback: defaultWidth),
      height: _readPositive(json, "height", fallback: defaultHeight),
    );
  }

  Map<String, dynamic> toJson() => {"width": width, "height": height};

  @override
  bool operator ==(Object other) =>
      other is ControlCanvas && other.width == width && other.height == height;

  @override
  int get hashCode => Object.hash(width, height);

  @override
  String toString() => "ControlCanvas(${width}x$height)";
}

class ControlLayout {
  /// Newest layout schema this app understands.
  static const currentSchemaVersion = 1;

  /// Version of the document schema.
  final int schemaVersion;

  /// Stable identity of the layout, independent of its display name.
  final String id;

  /// Icon from the built-in [ControlIcon] catalog.
  ///
  /// Exactly one of [icon] and [customIconPath] is set.
  final ControlIcon? icon;

  /// Path to a user-supplied icon image.
  ///
  /// Exactly one of [icon] and [customIconPath] is set.
  final String? customIconPath;

  final String name;
  final String author;

  /// Canvas the normalized control geometry was authored against.
  final ControlCanvas canvas;

  final List<ControlUnit> controls;

  const ControlLayout({
    this.schemaVersion = currentSchemaVersion,
    required this.id,
    this.icon,
    this.customIconPath,
    required this.name,
    required this.author,
    this.canvas = const ControlCanvas(),
    required this.controls,
  }) : assert(schemaVersion > 0),
       assert(id != ""),
       assert(
         (icon == null) != (customIconPath == null),
         "Exactly one of icon or customIconPath must be set.",
       );

  /// Parse a layout from its JSON representation.
  ///
  /// Every control is parsed before returning, so all failures are reported
  /// together as a [LayoutParseException] instead of stopping at the first
  /// one. A layout with any invalid control is rejected as a whole: silently
  /// dropping controls produces a pad that looks fine but is missing input.
  ///
  /// Layout-level problems (unknown schema version, missing identity, icon
  /// exclusivity, invalid canvas) throw a [FormatException].
  factory ControlLayout.fromJson(Map<String, dynamic> json) {
    final schemaVersion = _readSchemaVersion(json["schema_version"]);

    if (schemaVersion != currentSchemaVersion) {
      throw FormatException(
        'Unsupported layout schema version $schemaVersion; '
        'this app supports version $currentSchemaVersion.',
      );
    }

    final id = _readRequiredString(json, "id");
    final name = _readRequiredString(json, "name");
    final author = _readRequiredString(json, "author");
    final icon = json["icon"] == null
        ? null
        : ControlIcon.fromJson(json["icon"]);
    final customIconPath = _readOptionalString(json, "custom_icon_path");

    if ((icon == null) == (customIconPath == null)) {
      throw const FormatException(
        'Exactly one of "icon" or "custom_icon_path" must be set.',
      );
    }

    final canvas = ControlCanvas.fromJson(json["canvas"]);

    if (!json.containsKey("controls") || json["controls"] is! List) {
      throw ArgumentError.value(
        json["controls"],
        "controls",
        "Control must be a List!",
      );
    }

    final controls = <ControlUnit>[];
    final failures = <ControlExceptionData>[];
    final seenIds = <String>{};
    final rawControls = json["controls"] as List;

    for (var index = 0; index < rawControls.length; index++) {
      final entry = rawControls[index];

      if (entry is! Map<String, dynamic>) {
        failures.add((
          index: index,
          rawJson: jsonEncode(entry),
          reason: "expected an object, got ${entry.runtimeType}",
        ));
        continue;
      }

      try {
        final control = ControlUnit.fromJson(entry);

        if (!seenIds.add(control.id)) {
          failures.add((
            index: index,
            rawJson: jsonEncode(entry),
            reason: 'duplicate control id "${control.id}"',
          ));
          continue;
        }

        controls.add(control);
      } catch (e) {
        failures.add((
          index: index,
          rawJson: jsonEncode(entry),
          reason: e.toString(),
        ));
      }
    }

    if (failures.isNotEmpty) {
      throw LayoutParseException(failures);
    }

    return ControlLayout(
      schemaVersion: schemaVersion,
      id: id,
      icon: icon,
      customIconPath: customIconPath,
      name: name,
      author: author,
      canvas: canvas,
      controls: List.unmodifiable(controls),
    );
  }

  Map<String, dynamic> toJson() => {
    "schema_version": schemaVersion,
    "id": id,
    if (icon case final icon?) "icon": icon.jsonName,
    if (customIconPath != null) "custom_icon_path": customIconPath,
    "name": name,
    "author": author,
    "canvas": canvas.toJson(),
    "controls": [for (final control in controls) control.toJson()],
  };

  @override
  bool operator ==(Object other) =>
      other is ControlLayout &&
      other.schemaVersion == schemaVersion &&
      other.id == id &&
      other.icon == icon &&
      other.customIconPath == customIconPath &&
      other.name == name &&
      other.author == author &&
      other.canvas == canvas &&
      _listEquals(other.controls, controls);

  @override
  int get hashCode => Object.hash(
    schemaVersion,
    id,
    icon,
    customIconPath,
    name,
    author,
    canvas,
    Object.hashAll(controls),
  );
}

bool _listEquals(List<ControlUnit> a, List<ControlUnit> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;

  for (var index = 0; index < a.length; index++) {
    if (a[index] != b[index]) return false;
  }

  return true;
}

int _readSchemaVersion(Object? raw) {
  if (raw is! int) {
    throw FormatException(
      '"schema_version" must be an int, got ${raw.runtimeType}.',
    );
  }

  if (raw <= 0) {
    throw FormatException('"schema_version" must be > 0, got $raw.');
  }

  return raw;
}

String _readRequiredString(Map<String, dynamic> json, String field) {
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

  if (raw.isEmpty) {
    throw FormatException('"$field" must not be empty.');
  }

  return raw;
}

double _readPositive(
  Map<String, dynamic> json,
  String field, {
  required double fallback,
}) {
  final raw = json[field];
  if (raw == null) return fallback;

  if (raw is! num) {
    throw FormatException('"$field" must be a number, got ${raw.runtimeType}.');
  }

  final value = raw.toDouble();
  if (!value.isFinite || value <= 0) {
    throw FormatException('"$field" must be a finite number > 0, got $raw.');
  }

  return value;
}
