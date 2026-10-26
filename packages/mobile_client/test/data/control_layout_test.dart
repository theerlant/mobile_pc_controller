import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_client/components/control_icon_data.dart';
import 'package:mobile_client/data/control_layout/control_exception.dart';
import 'package:mobile_client/data/control_layout/control_icon.dart';
import 'package:mobile_client/data/control_layout/control_layout.dart';
import 'package:mobile_client/data/control_layout/control_unit.dart';

Map<String, dynamic> _layoutJson() => {
  "schema_version": 1,
  "id": "test_layout",
  "icon": "game_controller",
  "name": "Test Layout",
  "author": "tester",
  "canvas": {"width": 1920.0, "height": 1080.0},
  "controls": [
    {
      "id": "stick_left",
      "type": "analog",
      "dimension": 0.25,
      "x_offset": 0.2,
      "y_offset": 0.7,
      "x_target": {
        "kind": "xinput_thumb",
        "stick": "left",
        "axis": "x",
        "inverted": false,
      },
      "y_target": {
        "kind": "xinput_thumb",
        "stick": "left",
        "axis": "y",
        "inverted": true,
      },
    },
    {
      "id": "wheel",
      "type": "steer",
      "dimension": 0.2,
      "x_offset": 0.1,
      "y_offset": 0.8,
      "axis_target": {"kind": "generic_axis", "axis": "x", "inverted": false},
      "max_rotation_degree": 810.0,
      "return_to_center": true,
      "center_degree_per_second": 270.0,
    },
    {
      "id": "throttle",
      "type": "pedal",
      "dimension": 0.08,
      "length": 0.3,
      "x_offset": 0.9,
      "y_offset": 0.5,
      "axis_target": {
        "kind": "xinput_trigger",
        "trigger": "right",
        "inverted": false,
      },
      "orientation": "vert",
      "return_to_center": true,
    },
    {
      "id": "button_a",
      "type": "button",
      "dimension": 0.08,
      "x_offset": 0.8,
      "y_offset": 0.3,
      "rotation": 0.0,
      "target_button": {"kind": "xinput_button", "button": "a"},
      "toggle_mode": false,
      "shape": "circle",
      "text_child": "A",
    },
    {
      "id": "dpad",
      "type": "dpad",
      "dimension": 0.15,
      "x_offset": 0.4,
      "y_offset": 0.8,
      "target": {"kind": "xinput_dpad"},
    },
  ],
};

Map<String, dynamic> _customIconLayoutJson() {
  final json = _layoutJson();
  json.remove("icon");
  json["custom_icon_path"] = "assets/icons/custom.png";
  return json;
}

List<dynamic> _controlsOf(Map<String, dynamic> json) =>
    json["controls"] as List<dynamic>;

Map<String, dynamic> _controlAt(Map<String, dynamic> json, int index) =>
    _controlsOf(json)[index] as Map<String, dynamic>;

Matcher _parseFailure({int? index}) {
  final matcher = isA<LayoutParseException>();

  if (index == null) return throwsA(matcher);

  return throwsA(
    matcher.having(
      (exception) => exception.failedControls.single.index,
      'failed index',
      index,
    ),
  );
}

void main() {
  group('ControlLayout JSON', () {
    test('round-trips every control type', () {
      final layout = ControlLayout.fromJson(_layoutJson());

      expect(layout.controls, hasLength(5));
      expect(layout.schemaVersion, ControlLayout.currentSchemaVersion);
      expect(layout.id, "test_layout");
      expect(layout.icon, ControlIcon.gameController);
      expect(layout.customIconPath, isNull);
      expect(layout.canvas, const ControlCanvas());
      expect(layout.toJson(), _layoutJson());
      expect(ControlLayout.fromJson(layout.toJson()).toJson(), layout.toJson());
    });

    test('round-trips a custom icon instead of a catalog icon', () {
      final layout = ControlLayout.fromJson(_customIconLayoutJson());

      expect(layout.icon, isNull);
      expect(layout.customIconPath, "assets/icons/custom.png");
      expect(layout.toJson(), _customIconLayoutJson());
    });

    test('omits the unused icon field from JSON', () {
      final catalogIcon = ControlLayout.fromJson(_layoutJson()).toJson();
      final customIcon = ControlLayout.fromJson(_customIconLayoutJson())
          .toJson();

      expect(catalogIcon, isNot(contains("custom_icon_path")));
      expect(customIcon, isNot(contains("icon")));
    });

    test('serializes controls as a List', () {
      final json = ControlLayout.fromJson(_layoutJson()).toJson();

      expect(json["controls"], isA<List<Map<String, dynamic>>>());
    });

    test('exposes an unmodifiable controls list', () {
      final layout = ControlLayout.fromJson(_layoutJson());

      expect(
        () => layout.controls.add(layout.controls.first),
        throwsUnsupportedError,
      );
    });

    test('defaults a missing canvas to 1920x1080', () {
      final json = _layoutJson();
      json.remove("canvas");

      final layout = ControlLayout.fromJson(json);

      expect(layout.canvas.width, ControlCanvas.defaultWidth);
      expect(layout.canvas.height, ControlCanvas.defaultHeight);
    });

    test('round-trips a non-default canvas', () {
      final json = _layoutJson();
      json["canvas"] = {"width": 1280.0, "height": 720.0};

      final layout = ControlLayout.fromJson(json);

      expect(layout.canvas.aspectRatio, closeTo(16 / 9, 1e-9));
      expect(layout.toJson()["canvas"], {"width": 1280.0, "height": 720.0});
    });

    test('throws when controls is not a List', () {
      final json = _layoutJson();
      json["controls"] = "nope";

      expect(() => ControlLayout.fromJson(json), throwsArgumentError);
    });
  });

  group('ControlLayout validation', () {
    test('rejects an unsupported schema version', () {
      final json = _layoutJson();
      json["schema_version"] = 2;

      expect(() => ControlLayout.fromJson(json), throwsFormatException);
    });

    test('rejects a missing schema version', () {
      final json = _layoutJson();
      json.remove("schema_version");

      expect(() => ControlLayout.fromJson(json), throwsFormatException);
    });

    test('rejects a missing layout id', () {
      final json = _layoutJson();
      json.remove("id");

      expect(() => ControlLayout.fromJson(json), throwsFormatException);
    });

    test('rejects a layout with both icon fields set', () {
      final json = _layoutJson();
      json["custom_icon_path"] = "assets/icons/custom.png";

      expect(() => ControlLayout.fromJson(json), throwsFormatException);
    });

    test('rejects a layout with no icon field set', () {
      final json = _layoutJson();
      json.remove("icon");

      expect(() => ControlLayout.fromJson(json), throwsFormatException);
    });

    test('rejects an icon outside the catalog', () {
      final json = _layoutJson();
      json["icon"] = "racing_helmet";

      expect(() => ControlLayout.fromJson(json), throwsFormatException);
    });

    test('rejects a non-object canvas', () {
      final json = _layoutJson();
      json["canvas"] = "1920x1080";

      expect(() => ControlLayout.fromJson(json), throwsFormatException);
    });

    test('rejects a non-positive canvas size', () {
      final json = _layoutJson();
      json["canvas"] = {"width": 0, "height": 1080};

      expect(() => ControlLayout.fromJson(json), throwsFormatException);
    });
  });

  group('ControlLayout control failures', () {
    test('reports a control with an unknown type', () {
      final json = _layoutJson();
      json["controls"] = [
        ..._controlsOf(json),
        {"id": "broken", "type": "unknown"},
      ];

      expect(() => ControlLayout.fromJson(json), _parseFailure(index: 5));
    });

    test('reports a non-object control entry', () {
      final json = _layoutJson();
      json["controls"] = [..._controlsOf(json), 42];

      expect(() => ControlLayout.fromJson(json), _parseFailure(index: 5));
    });

    test('reports a control whose target is the wrong family', () {
      final json = _layoutJson();
      json["controls"] = [
        ..._controlsOf(json),
        {
          "id": "broken",
          "type": "button",
          "dimension": 0.08,
          "x_offset": 0.8,
          "y_offset": 0.3,
          "rotation": 0.0,
          "target_button": {"kind": "generic_axis", "axis": "x"},
          "toggle_mode": false,
        },
      ];

      expect(() => ControlLayout.fromJson(json), _parseFailure(index: 5));
    });

    test('reports a control with an unknown pedal orientation', () {
      final json = _layoutJson();
      _controlAt(json, 2)["orientation"] = "sideways";

      expect(() => ControlLayout.fromJson(json), _parseFailure(index: 2));
    });

    test('reports a control with an unknown button shape', () {
      final json = _layoutJson();
      _controlAt(json, 3)["shape"] = "triangle";

      expect(() => ControlLayout.fromJson(json), _parseFailure(index: 3));
    });

    test('reports a button icon outside the catalog', () {
      final json = _layoutJson();
      _controlAt(json, 3)["icon_child"] = "racing_helmet";

      expect(() => ControlLayout.fromJson(json), _parseFailure(index: 3));
    });

    test('reports a control without an id', () {
      final json = _layoutJson();
      _controlAt(json, 0).remove("id");

      expect(() => ControlLayout.fromJson(json), _parseFailure(index: 0));
    });

    test('reports a duplicate control id', () {
      final json = _layoutJson();
      final duplicate = Map<String, dynamic>.from(_controlAt(json, 0));
      json["controls"] = [..._controlsOf(json), duplicate];

      try {
        ControlLayout.fromJson(json);
        fail("expected a LayoutParseException");
      } on LayoutParseException catch (e) {
        expect(e.failedControls.single.index, 5);
        expect(e.failedControls.single.reason, contains("duplicate"));
        expect(e.failedControls.single.reason, contains("stick_left"));
      }
    });

    test('reports geometry outside the normalized range', () {
      for (final (field, value) in [
        ("dimension", 0.0),
        ("dimension", 1.5),
        ("x_offset", -0.1),
        ("x_offset", 1.1),
        ("y_offset", -0.1),
        ("y_offset", 1.1),
      ]) {
        final json = _layoutJson();
        _controlAt(json, 0)[field] = value;

        expect(
          () => ControlLayout.fromJson(json),
          _parseFailure(index: 0),
          reason: "$field = $value",
        );
      }
    });

    test('reports every failed control in one pass', () {
      final json = _layoutJson();
      json["controls"] = [
        ..._controlsOf(json),
        42,
        {"type": "unknown"},
      ];

      try {
        ControlLayout.fromJson(json);
        fail("expected a LayoutParseException");
      } on LayoutParseException catch (e) {
        expect(e.failedControls.map((failure) => failure.index), [5, 6]);
        expect(e.toString(), contains("[5]"));
        expect(e.toString(), contains("[6]"));
      }
    });

    test('round-trips the optional button children', () {
      final layout = ControlLayout.fromJson(_layoutJson());
      final button = layout.controls.whereType<ButtonControlUnit>().single;
      final reparsed = ControlLayout.fromJson(layout.toJson());

      expect(button.textChild, "A");
      expect(button.iconChild, isNull);
      expect(
        reparsed.controls.whereType<ButtonControlUnit>().single.textChild,
        "A",
      );
    });

    test('round-trips a catalog icon on a button', () {
      final json = _layoutJson();
      _controlAt(json, 3)["icon_child"] = "arrow_up";

      final layout = ControlLayout.fromJson(json);
      final button = layout.controls.whereType<ButtonControlUnit>().single;
      final reparsed = ControlLayout.fromJson(layout.toJson());

      expect(button.iconChild, ControlIcon.arrowUp);
      expect(reparsed.toJson(), json);
    });
  });

  group('ControlLayout equality', () {
    test('two parses of the same JSON are equal', () {
      final first = ControlLayout.fromJson(_layoutJson());
      final second = ControlLayout.fromJson(_layoutJson());

      expect(first, second);
      expect(first.hashCode, second.hashCode);
    });

    test('layouts with a different id are not equal', () {
      final json = _layoutJson();
      json["id"] = "other_layout";

      expect(
        ControlLayout.fromJson(_layoutJson()),
        isNot(ControlLayout.fromJson(json)),
      );
    });

    test('layouts with a different control are not equal', () {
      final json = _layoutJson();
      _controlAt(json, 0)["dimension"] = 0.3;

      expect(
        ControlLayout.fromJson(_layoutJson()),
        isNot(ControlLayout.fromJson(json)),
      );
    });

    test('layouts with a different canvas are not equal', () {
      final json = _layoutJson();
      json["canvas"] = {"width": 1280.0, "height": 720.0};

      expect(
        ControlLayout.fromJson(_layoutJson()),
        isNot(ControlLayout.fromJson(json)),
      );
    });
  });

  group('ControlUnit', () {
    test('derives type from kind', () {
      final layout = ControlLayout.fromJson(_layoutJson());

      for (final control in layout.controls) {
        expect(control.type, control.kind.jsonName);
      }
    });

    test('units with different ids are not equal', () {
      final json = _layoutJson();
      _controlAt(json, 0)["id"] = "stick_right";

      final first = ControlLayout.fromJson(_layoutJson()).controls.first;
      final second = ControlLayout.fromJson(json).controls.first;

      expect(first, isNot(second));
    });
  });

  group('ControlKind', () {
    test('parses every known type', () {
      for (final kind in ControlKind.values) {
        expect(ControlKind.fromJson(kind.jsonName), kind);
      }
    });

    test('throws on an unknown type', () {
      expect(() => ControlKind.fromJson("unknown"), throwsFormatException);
      expect(() => ControlKind.fromJson(1), throwsFormatException);
    });
  });

  group('ButtonShape', () {
    test('parses every known shape', () {
      for (final shape in ButtonShape.values) {
        expect(ButtonShape.fromJson(shape.jsonName), shape);
      }
    });

    test('throws on an unknown shape', () {
      expect(() => ButtonShape.fromJson("triangle"), throwsFormatException);
      expect(() => ButtonShape.fromJson(null), throwsFormatException);
    });
  });

  group('ControlIcon', () {
    test('parses every catalog value', () {
      for (final icon in ControlIcon.values) {
        expect(ControlIcon.fromJson(icon.jsonName), icon);
      }
    });

    test('JSON names are unique', () {
      final names = ControlIcon.values.map((icon) => icon.jsonName);

      expect(names.toSet(), hasLength(ControlIcon.values.length));
    });

    test('throws on an unknown, non-string, or empty name', () {
      expect(
        () => ControlIcon.fromJson("racing_helmet"),
        throwsFormatException,
      );
      expect(() => ControlIcon.fromJson(1), throwsFormatException);
      expect(() => ControlIcon.fromJson(""), throwsFormatException);
    });

    test('every catalog value maps to a Phosphor glyph', () {
      for (final icon in ControlIcon.values) {
        expect(icon.data.fontFamily, "PhosphorRegular", reason: icon.jsonName);
        expect(icon.data, isA<IconData>(), reason: icon.jsonName);
      }
    });
  });

  group('PedalOrientation', () {
    test('parses every known value', () {
      for (final orientation in PedalOrientation.values) {
        expect(PedalOrientation.fromString(orientation.value), orientation);
      }
    });

    test('throws on an unknown value', () {
      expect(() => PedalOrientation.fromString("sideways"), throwsStateError);
    });
  });
}
