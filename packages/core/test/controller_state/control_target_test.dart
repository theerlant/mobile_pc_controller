import 'package:core/controller_state/control_target.dart';
import 'package:core/controller_state/src/xinput_buttons_bitmask.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ControlTarget JSON', () {
    final targets = <ControlTarget>[
      const GenericAxisTarget(GenericAxis.rx, inverted: true),
      const GenericButtonTarget(31),
      const GenericDpadTarget(),
      const XInputThumbTarget(XInputThumbstick.right, ThumbstickAxis.y),
      const XInputTriggerTarget(XInputTrigger.left, inverted: true),
      const XInputButtonTarget(XInputButton.leftShoulder),
      const XInputDpadTarget(),
    ];

    for (final target in targets) {
      test('round-trips ${target.toJson()["kind"]}', () {
        expect(ControlTarget.fromJson(target.toJson()), target);
      });
    }

    test('inverted defaults to false', () {
      final target = ControlTarget.fromJson({
        'kind': 'xinput_trigger',
        'trigger': 'left',
      });

      expect(target, const XInputTriggerTarget(XInputTrigger.left));
    });

    test('rejects an unknown kind', () {
      expect(
        () => ControlTarget.fromJson({'kind': 'nope'}),
        throwsFormatException,
      );
    });

    test('rejects a non-object target', () {
      expect(
        () => ControlTarget.fromJson('generic_axis'),
        throwsFormatException,
      );
    });

    test('rejects an unknown axis', () {
      expect(
        () =>
            ControlTarget.fromJson({'kind': 'generic_axis', 'axis': 'slider'}),
        throwsFormatException,
      );
    });

    test('rejects an out-of-range generic button index', () {
      expect(
        () => ControlTarget.fromJson({'kind': 'generic_button', 'index': 32}),
        throwsFormatException,
      );
      expect(
        () => ControlTarget.fromJson({'kind': 'generic_button', 'index': -1}),
        throwsFormatException,
      );
    });

    test('rejects a target of the wrong family', () {
      expect(
        () => parseControlTarget<ButtonTarget>({
          'kind': 'generic_axis',
          'axis': 'x',
        }, field: 'target_button'),
        throwsFormatException,
      );
      expect(
        () => parseControlTarget<DpadTarget>({
          'kind': 'xinput_button',
          'button': 'a',
        }, field: 'target'),
        throwsFormatException,
      );
    });

    test('accepts button and continuous targets as press targets', () {
      const targets = <PressTarget>[
        GenericButtonTarget(3),
        XInputButtonTarget(XInputButton.a),
        GenericAxisTarget(GenericAxis.x),
        GenericAxisTarget(GenericAxis.rz, inverted: true),
        XInputThumbTarget(XInputThumbstick.left, ThumbstickAxis.y),
        XInputTriggerTarget(XInputTrigger.left),
      ];

      for (final target in targets) {
        expect(
          parseControlTarget<PressTarget>(
            target.toJson(),
            field: 'target_button',
          ),
          target,
        );
      }

      expect(
        () => parseControlTarget<PressTarget>({
          'kind': 'xinput_dpad',
        }, field: 'target_button'),
        throwsFormatException,
      );
    });
  });

  group('XInputButton', () {
    test('masks match the protocol constants', () {
      const expected = {
        XInputButton.dpadUp: xinputDpadUpMask,
        XInputButton.dpadDown: xinputDpadDownMask,
        XInputButton.dpadLeft: xinputDpadLeftMask,
        XInputButton.dpadRight: xinputDpadRightMask,
        XInputButton.start: xinputStartMask,
        XInputButton.back: xinputBackMask,
        XInputButton.leftThumb: xinputLeftThumbMask,
        XInputButton.rightThumb: xinputRightThumbMask,
        XInputButton.leftShoulder: xinputLeftShoulderMask,
        XInputButton.rightShoulder: xinputRightShoulderMask,
        XInputButton.guide: xinputGuideMask,
        XInputButton.a: xinputAMask,
        XInputButton.b: xinputBMask,
        XInputButton.x: xinputXMask,
        XInputButton.y: xinputYMask,
      };

      for (final entry in expected.entries) {
        expect(entry.key.mask, entry.value, reason: entry.key.jsonName);
      }
    });

    test('JSON names are unique and parse back', () {
      final names = XInputButton.values.map((button) => button.jsonName);

      expect(names.toSet(), hasLength(XInputButton.values.length));

      for (final button in XInputButton.values) {
        expect(XInputButton.fromJsonName(button.jsonName), button);
      }
    });

    test('rejects an unknown JSON name', () {
      expect(() => XInputButton.fromJsonName('select'), throwsFormatException);
    });
  });
}
