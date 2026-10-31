import 'dart:convert';

import 'package:mobile_client/domain/layouts/entities/control_exception.dart';
import 'package:mobile_client/domain/layouts/entities/control_icon.dart';
import 'package:mobile_client/domain/layouts/entities/control_unit.dart';

class ControlLayout {
  /// Newest layout schema this app understands.
  static const currentSchemaVersion = 1;

  /// Character set allowed in a layout id.
  ///
  /// The id is part of the file name (`<id>.layout.json`), so only portable,
  /// path-safe characters are accepted. This also stops a hand-edited or
  /// imported document from addressing files outside the layout directory.
  static final _validId = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

  /// Whether [id] can be used as a layout id (and therefore as a file name).
  static bool isValidId(String id) => _validId.hasMatch(id);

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

  final List<ControlUnit> controls;

  final bool builtin;

  const ControlLayout._({
    required this.schemaVersion,
    required this.id,
    required this.icon,
    required this.customIconPath,
    required this.name,
    required this.author,
    required this.controls,
    required this.builtin,
  });

  /// Create a layout, validating everything that is written to disk.
  ///
  /// The validation is deliberately not an assert: this constructor is the last
  /// gate before a document is persisted, and asserts are stripped from
  /// release builds. A layout that violates an invariant here would become an
  /// unreadable file (see [fromJson]).
  ///
  /// [name] and [author] are trimmed; blank values are rejected because
  /// [fromJson] cannot read them back.
  factory ControlLayout({
    int schemaVersion = currentSchemaVersion,
    required String id,
    ControlIcon? icon,
    String? customIconPath,
    required String name,
    required String author,
    required List<ControlUnit> controls,
    bool builtin = false,
  }) {
    if (!isValidId(id)) {
      throw ArgumentError.value(
        id,
        "id",
        "must be 1-64 characters of A-Z, a-z, 0-9, '_' or '-'",
      );
    }

    if (schemaVersion <= 0 || schemaVersion > currentSchemaVersion) {
      throw ArgumentError.value(
        schemaVersion,
        "schemaVersion",
        "must be between 1 and $currentSchemaVersion",
      );
    }

    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError.value(name, "name", "must not be blank");
    }

    final trimmedAuthor = author.trim();
    if (trimmedAuthor.isEmpty) {
      throw ArgumentError.value(author, "author", "must not be blank");
    }

    if ((icon == null) == (customIconPath == null)) {
      throw ArgumentError(
        "Exactly one of icon and customIconPath must be set.",
      );
    }

    final trimmedIconPath = customIconPath?.trim();
    if (customIconPath != null && trimmedIconPath!.isEmpty) {
      throw ArgumentError.value(
        customIconPath,
        "customIconPath",
        "must not be blank",
      );
    }

    final seenIds = <String>{};
    for (final control in controls) {
      control.validate();

      if (!seenIds.add(control.id)) {
        throw ArgumentError.value(
          control.id,
          "controls",
          "duplicate control id",
        );
      }
    }

    return ControlLayout._(
      schemaVersion: schemaVersion,
      id: id,
      icon: icon,
      customIconPath: trimmedIconPath,
      name: trimmedName,
      author: trimmedAuthor,
      controls: List.unmodifiable(controls),
      builtin: builtin,
    );
  }

  /// Parse a layout from its JSON representation.
  ///
  /// Every control is parsed before returning, so all failures are reported
  /// together as a [IncompleteLayoutException] instead of stopping at the first
  /// one. A layout with any invalid control is rejected as a whole: silently
  /// dropping controls produces a pad that looks fine but is missing input.
  ///
  /// Layout-level problems (unknown schema version, missing or malformed
  /// identity, icon exclusivity, invalid controls container) throw a
  /// [FormatException].
  factory ControlLayout.fromJson(Map<String, dynamic> json) {
    final schemaVersion = _readSchemaVersion(json["schema_version"]);

    if (schemaVersion != currentSchemaVersion) {
      throw FormatException(
        'Unsupported layout schema version $schemaVersion; '
        'this app supports version $currentSchemaVersion.',
      );
    }

    final id = _readRequiredString(json, "id");

    if (!isValidId(id)) {
      throw FormatException(
        '"id" must be 1-64 characters of A-Z, a-z, 0-9, "_" or "-", '
        'got "$id".',
      );
    }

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

    if (!json.containsKey("controls") || json["controls"] is! List) {
      throw FormatException(
        '"controls" must be a List, got ${json["controls"].runtimeType}.',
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
      throw IncompleteLayoutException(id, name, failures);
    }

    return ControlLayout(
      schemaVersion: schemaVersion,
      id: id,
      icon: icon,
      customIconPath: customIconPath,
      name: name,
      author: author,
      controls: controls,
    );
  }

  Map<String, dynamic> toJson() => {
    "schema_version": schemaVersion,
    "id": id,
    if (icon case final icon?) "icon": icon.jsonName,
    if (customIconPath != null) "custom_icon_path": customIconPath,
    "name": name,
    "author": author,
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
      _listEquals(other.controls, controls);

  @override
  int get hashCode => Object.hash(
    schemaVersion,
    id,
    icon,
    customIconPath,
    name,
    author,
    Object.hashAll(controls),
  );

  @override
  String toString() =>
      'ControlLayout(id: $id, name: $name, author: $author, '
      'controls: ${controls.length})';

  /// Copy this layout, replacing only the provided fields.
  ///
  /// The icon pair is intentionally not part of [copyWith]: [icon] and
  /// [customIconPath] are mutually exclusive, so nullable parameters could not
  /// express "switch to the other kind". Use [withCatalogIcon] or
  /// [withCustomIcon] instead.
  ControlLayout copyWith({
    int? schemaVersion,
    String? id,
    String? name,
    String? author,
    List<ControlUnit>? controls,
  }) {
    return ControlLayout(
      schemaVersion: schemaVersion ?? this.schemaVersion,
      id: id ?? this.id,
      icon: icon,
      customIconPath: customIconPath,
      name: name ?? this.name,
      author: author ?? this.author,
      controls: controls == null ? this.controls : List.unmodifiable(controls),
    );
  }

  /// Replace the layout icon with an icon from the [ControlIcon] catalog.
  ControlLayout withCatalogIcon(ControlIcon icon) => _copyWithIcon(icon: icon);

  /// Replace the layout icon with a user supplied image path.
  ControlLayout withCustomIcon(String path) =>
      _copyWithIcon(customIconPath: path);

  ControlLayout _copyWithIcon({ControlIcon? icon, String? customIconPath}) {
    return ControlLayout(
      schemaVersion: schemaVersion,
      id: id,
      icon: icon,
      customIconPath: customIconPath,
      name: name,
      author: author,
      controls: controls,
    );
  }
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

  if (raw.trim().isEmpty) {
    throw FormatException('"$field" must not be blank.');
  }

  return raw;
}
