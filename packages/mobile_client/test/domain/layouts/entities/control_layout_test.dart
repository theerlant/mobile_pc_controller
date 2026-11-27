import 'package:core/controller_state/control_target.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_client/components/control_icon_data.dart';
import 'package:mobile_client/domain/layouts/entities/control_exception.dart';
import 'package:mobile_client/domain/layouts/entities/control_button_shape.dart';
import 'package:mobile_client/domain/layouts/entities/control_icon.dart';
import 'package:mobile_client/domain/layouts/entities/control_layout.dart';
import 'package:mobile_client/domain/layouts/entities/control_unit.dart';

Map<String, dynamic> _layoutJson() => {
  "schema_version": 1,
  "id": "test_layout",
  "icon": "game_controller",
  "name": "Test Layout",
  "author": "tester",
  "controls": [
    {
      "id": "stick_left",
      "type": "analog",
      "dimension": 0.25,
      "x_offset": 0.2,
      "y_offset": 0.7,
      "x_anchor": "start",
      "y_anchor": "start",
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
      "x_anchor": "start",
      "y_anchor": "end",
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
      "x_anchor": "end",
      "y_anchor": "start",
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
      "x_anchor": "start",
      "y_anchor": "start",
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
      "x_anchor": "start",
      "y_anchor": "start",
      "target": {"kind": "xinput_dpad"},
    },
    {
      "id": "face_buttons",
      "type": "button_group",
      "dimension": 0.2,
      "x_offset": 0.7,
      "y_offset": 0.7,
      "x_anchor": "start",
      "y_anchor": "start",
      "toggle_mode": false,
      "shape": "circle",
      "buttons": [
        {
          "target_button": {"kind": "xinput_button", "button": "y"},
          "text_child": "Y",
        },
        {
          "target_button": {"kind": "xinput_button", "button": "b"},
          "text_child": "B",
        },
        {
          "target_button": {"kind": "xinput_button", "button": "a"},
          "text_child": "A",
        },
        {
          "target_button": {"kind": "xinput_button", "button": "x"},
          "text_child": "X",
        },
      ],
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
  final matcher = isA<IncompleteLayoutException>();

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

      expect(layout.controls, hasLength(6));
      expect(layout.id, "test_layout");
      expect(layout.icon, ControlIcon.gameController);
      expect(layout.customIconPath, isNull);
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

    test('throws when controls is not a List', () {
      final json = _layoutJson();
      json["controls"] = "nope";

      expect(() => ControlLayout.fromJson(json), throwsFormatException);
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

    test('rejects a layout id that is not file-name safe', () {
      for (final id in ["../escape", "a/b", "a b", "", "x" * 65]) {
        final json = _layoutJson();
        json["id"] = id;

        expect(
          () => ControlLayout.fromJson(json),
          throwsFormatException,
          reason: 'id "$id"',
        );
      }
    });

    test('rejects a blank layout name', () {
      final json = _layoutJson();
      json["name"] = "   ";

      expect(() => ControlLayout.fromJson(json), throwsFormatException);
    });

    test('rejects a blank layout author', () {
      final json = _layoutJson();
      json["author"] = "";

      expect(() => ControlLayout.fromJson(json), throwsFormatException);
    });

    test('rejects a blank custom icon path', () {
      final json = _customIconLayoutJson();
      json["custom_icon_path"] = "   ";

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
  });

  group('ControlLayout control failures', () {
    test('reports a control with an unknown type', () {
      final json = _layoutJson();
      json["controls"] = [
        ..._controlsOf(json),
        {"id": "broken", "type": "unknown"},
      ];

      expect(() => ControlLayout.fromJson(json), _parseFailure(index: 6));
    });

    test('reports a non-object control entry', () {
      final json = _layoutJson();
      json["controls"] = [..._controlsOf(json), 42];

      expect(() => ControlLayout.fromJson(json), _parseFailure(index: 6));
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
          "target_button": {"kind": "xinput_dpad"},
          "toggle_mode": false,
        },
      ];

      expect(() => ControlLayout.fromJson(json), _parseFailure(index: 6));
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

    test('reports a blank button label', () {
      final json = _layoutJson();
      _controlAt(json, 3)["text_child"] = "   ";

      expect(() => ControlLayout.fromJson(json), _parseFailure(index: 3));
    });

    test('reports a blank control id', () {
      final json = _layoutJson();
      _controlAt(json, 0)["id"] = " ";

      expect(() => ControlLayout.fromJson(json), _parseFailure(index: 0));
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
        fail("expected an IncompleteLayoutException");
      } on IncompleteLayoutException catch (e) {
        expect(e.failedControls.single.index, 6);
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

    test('reports an unknown or non-string anchor', () {
      for (final field in ["x_anchor", "y_anchor"]) {
        for (final anchor in ["middle", 1, true]) {
          final json = _layoutJson();
          _controlAt(json, 0)[field] = anchor;

          expect(
            () => ControlLayout.fromJson(json),
            _parseFailure(index: 0),
            reason: '$field = $anchor',
          );
        }
      }
    });

    test('defaults missing anchors to start', () {
      final json = _layoutJson();
      _controlAt(json, 0).remove("x_anchor");
      _controlAt(json, 0).remove("y_anchor");

      final control = ControlLayout.fromJson(json).controls.first;

      expect(control.xAnchor, ControlAnchor.start);
      expect(control.yAnchor, ControlAnchor.start);
    });

    test('round-trips every anchor combination', () {
      for (final xAnchor in ControlAnchor.values) {
        for (final yAnchor in ControlAnchor.values) {
          final json = _layoutJson();
          _controlAt(json, 0)["x_anchor"] = xAnchor.jsonName;
          _controlAt(json, 0)["y_anchor"] = yAnchor.jsonName;

          final layout = ControlLayout.fromJson(json);

          expect(layout.controls.first.xAnchor, xAnchor);
          expect(layout.controls.first.yAnchor, yAnchor);
          expect(layout.toJson(), json);
        }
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
        fail("expected an IncompleteLayoutException");
      } on IncompleteLayoutException catch (e) {
        expect(e.failedControls.map((failure) => failure.index), [6, 7]);
        expect(e.toString(), contains("[6]"));
        expect(e.toString(), contains("[7]"));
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

    test('round-trips a button driving a trigger', () {
      final json = _layoutJson();
      _controlAt(json, 3)["target_button"] = {
        "kind": "xinput_trigger",
        "trigger": "left",
        "inverted": false,
      };

      final layout = ControlLayout.fromJson(json);
      final button = layout.controls.whereType<ButtonControlUnit>().single;

      expect(
        button.targetButton,
        const XInputTriggerTarget(XInputTrigger.left),
      );
      expect(layout.toJson(), json);
    });

    test('round-trips a button driving an axis', () {
      for (final targetJson in [
        {"kind": "generic_axis", "axis": "rz", "inverted": true},
        {
          "kind": "xinput_thumb",
          "stick": "left",
          "axis": "y",
          "inverted": false,
        },
      ]) {
        final json = _layoutJson();
        _controlAt(json, 3)["target_button"] = targetJson;

        final layout = ControlLayout.fromJson(json);
        final button = layout.controls.whereType<ButtonControlUnit>().single;

        expect(button.targetButton.toJson(), targetJson);
        expect(layout.toJson(), json);
      }
    });
  });

  group('ControlLayout authoring', () {
    ControlLayout parsed() => ControlLayout.fromJson(_layoutJson());

    test('rejects a blank name', () {
      expect(
        () => ControlLayout(
          id: "layout",
          icon: ControlIcon.car,
          name: "   ",
          author: "tester",
          controls: const [],
        ),
        throwsArgumentError,
      );
    });

    test('rejects a blank author', () {
      expect(
        () => ControlLayout(
          id: "layout",
          icon: ControlIcon.car,
          name: "Layout",
          author: " ",
          controls: const [],
        ),
        throwsArgumentError,
      );
    });

    test('rejects an id that is not file-name safe', () {
      expect(() => parsed().copyWith(id: "../escape"), throwsArgumentError);
    });

    test('rejects both or neither icon', () {
      expect(
        () => ControlLayout(
          id: "layout",
          name: "Layout",
          author: "tester",
          controls: const [],
        ),
        throwsArgumentError,
      );

      expect(
        () => ControlLayout(
          id: "layout",
          icon: ControlIcon.car,
          customIconPath: "assets/icons/custom.png",
          name: "Layout",
          author: "tester",
          controls: const [],
        ),
        throwsArgumentError,
      );
    });

    test('rejects duplicate control ids', () {
      final controls = parsed().controls;

      expect(
        () => ControlLayout(
          id: "layout",
          icon: ControlIcon.car,
          name: "Layout",
          author: "tester",
          controls: [controls.first, controls.first],
        ),
        throwsArgumentError,
      );
    });

    test('rejects a blank button label', () {
      final button = ButtonControlUnit(
        id: "button",
        dimension: 0.1,
        rotation: 0,
        targetButton: const XInputButtonTarget(XInputButton.a),
        toggleMode: false,
        textChild: "   ",
        xOffset: 0.5,
        yOffset: 0.5,
      );

      expect(
        () => ControlLayout(
          id: "layout",
          icon: ControlIcon.car,
          name: "Layout",
          author: "tester",
          controls: [button],
        ),
        throwsArgumentError,
      );
    });

    test('trims the name and author', () {
      final layout = ControlLayout(
        id: "layout",
        icon: ControlIcon.car,
        name: "  Layout  ",
        author: " tester ",
        controls: const [],
      );

      expect(layout.name, "Layout");
      expect(layout.author, "tester");
    });

    test('copyWith switches between catalog and custom icons', () {
      final withCustom = parsed().withCustomIcon("assets/icons/custom.png");

      expect(withCustom.icon, isNull);
      expect(withCustom.customIconPath, "assets/icons/custom.png");

      final backToCatalog = withCustom.withCatalogIcon(ControlIcon.trophy);

      expect(backToCatalog.icon, ControlIcon.trophy);
      expect(backToCatalog.customIconPath, isNull);
      expect(backToCatalog.toJson(), containsPair("icon", "trophy"));
      expect(backToCatalog.toJson(), isNot(contains("custom_icon_path")));
    });

    test('copyWith preserves the icon pair and replaces the name', () {
      final custom = parsed().withCustomIcon("assets/icons/custom.png");
      final renamed = custom.copyWith(name: "Renamed");

      expect(renamed.icon, isNull);
      expect(renamed.customIconPath, "assets/icons/custom.png");
      expect(renamed.name, "Renamed");
      expect(renamed.id, custom.id);
    });

    test('copyWith keeps the controls list unmodifiable', () {
      final copy = parsed().copyWith(name: "Renamed");

      expect(copy.name, "Renamed");
      expect(copy.controls, hasLength(6));
      expect(
        () => copy.controls.add(copy.controls.first),
        throwsUnsupportedError,
      );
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
      for (final shape in ControlButtonShape.values) {
        expect(ControlButtonShape.fromJson(shape.jsonName), shape);
      }
    });

    test('throws on an unknown shape', () {
      expect(
        () => ControlButtonShape.fromJson("triangle"),
        throwsFormatException,
      );
      expect(() => ControlButtonShape.fromJson(null), throwsFormatException);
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

  group('ControlAnchor', () {
    test('parses every known value', () {
      for (final anchor in ControlAnchor.values) {
        expect(ControlAnchor.fromJson(anchor.jsonName), anchor);
      }
    });

    test('JSON names are unique', () {
      final names = ControlAnchor.values.map((anchor) => anchor.jsonName);

      expect(names.toSet(), hasLength(ControlAnchor.values.length));
    });

    test('throws on an unknown or non-string value', () {
      expect(() => ControlAnchor.fromJson("middle"), throwsFormatException);
      expect(() => ControlAnchor.fromJson(null), throwsFormatException);
      expect(() => ControlAnchor.fromJson(1), throwsFormatException);
    });
  });

  group('PedalOrientation', () {
    test('parses every known value', () {
      for (final orientation in PedalOrientation.values) {
        expect(PedalOrientation.fromJson(orientation.jsonName), orientation);
      }
    });

    test('throws on an unknown or non-string value', () {
      expect(
        () => PedalOrientation.fromJson("sideways"),
        throwsFormatException,
      );
      expect(() => PedalOrientation.fromJson(null), throwsFormatException);
      expect(() => PedalOrientation.fromJson(1), throwsFormatException);
    });

    test('JSON names are unique', () {
      final names = PedalOrientation.values.map(
        (orientation) => orientation.jsonName,
      );

      expect(names.toSet(), hasLength(PedalOrientation.values.length));
    });
  });

  group('ButtonGroupControlUnit', () {
    Map<String, dynamic> buttonGroupJson({
      List<Map<String, dynamic>>? buttons,
    }) => {
      "id": "group",
      "type": "button_group",
      "dimension": 0.2,
      "x_offset": 0.5,
      "y_offset": 0.5,
      "x_anchor": "start",
      "y_anchor": "start",
      "toggle_mode": false,
      "shape": "circle",
      "buttons":
          buttons ??
          [
            {
              "target_button": {"kind": "xinput_button", "button": "a"},
              "text_child": "A",
            },
          ],
    };

    test('round-trips through JSON', () {
      final json = buttonGroupJson(
        buttons: [
          for (var i = 0; i < 4; i++)
            {
              "target_button": {"kind": "generic_button", "index": i},
              "text_child": "${i + 1}",
            },
        ],
      );

      final unit = ControlUnit.fromJson(json) as ButtonGroupControlUnit;

      expect(unit.buttons, hasLength(4));
      expect(unit.toJson(), json);
      expect(ControlUnit.fromJson(unit.toJson()).toJson(), unit.toJson());
    });

    test('supports 1 to 4 buttons', () {
      for (final count in [1, 2, 3, 4]) {
        final buttons = List.generate(
          count,
          (i) => {
            "target_button": {"kind": "generic_button", "index": i},
          },
        );
        final unit = ControlUnit.fromJson(
          buttonGroupJson(buttons: buttons),
        ) as ButtonGroupControlUnit;
        expect(unit.buttons, hasLength(count));
        expect(unit.toJson()["buttons"], hasLength(count));
      }
    });

    test('rejects empty or oversized button groups', () {
      for (final buttons in [
        <Map<String, dynamic>>[],
        List.generate(
          5,
          (i) => {
            "target_button": {"kind": "generic_button", "index": i},
          },
        ),
      ]) {
        expect(
          () => ControlUnit.fromJson(buttonGroupJson(buttons: buttons)),
          throwsFormatException,
        );
      }
    });

    test('rejects missing or non-list buttons', () {
      final missing = buttonGroupJson();
      missing.remove("buttons");
      expect(() => ControlUnit.fromJson(missing), throwsFormatException);

      final wrongType = buttonGroupJson();
      wrongType["buttons"] = "nope";
      expect(() => ControlUnit.fromJson(wrongType), throwsFormatException);
    });

    test('rejects invalid button entry', () {
      expect(
        () => ControlUnit.fromJson(
          buttonGroupJson(
            buttons: [
              {
                "target_button": {"kind": "xinput_dpad"},
              },
            ],
          ),
        ),
        throwsFormatException,
      );
    });

    test('validate rejects blank text', () {
      expect(
        () => ButtonGroupControlUnit(
          id: "g",
          dimension: 0.2,
          buttons: [
            ButtonGroupButtonUnit(
              targetButton: const XInputButtonTarget(XInputButton.a),
              textChild: " ",
            ),
          ],
          toggleMode: false,
          xOffset: 0.5,
          yOffset: 0.5,
        ).validate(),
        throwsArgumentError,
      );
    });
  });
}
