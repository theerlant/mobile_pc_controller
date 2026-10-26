import 'package:core/controller_state/controller_state_notifier.dart';
import 'package:core/controller_state/controller_state_xinput_helper.dart';
import 'package:core/controller_state/src/xinput_buttons_bitmask.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ControllerStateNotifier notifier;

  setUp(() => notifier = ControllerStateNotifier());
  tearDown(() => notifier.dispose());

  group('setXInputDpad', () {
    test('sets only the matching direction mask', () {
      final cases = <(String, (bool, bool, bool, bool), int)>[
        ('up', (true, false, false, false), xinputDpadUpMask),
        ('right', (false, true, false, false), xinputDpadRightMask),
        ('down', (false, false, true, false), xinputDpadDownMask),
        ('left', (false, false, false, true), xinputDpadLeftMask),
      ];

      for (final (name, flags, mask) in cases) {
        notifier.setXInputDpad(false, false, false, false);
        notifier.setXInputDpad(flags.$1, flags.$2, flags.$3, flags.$4);

        expect(
          notifier.state.xinputState.buttons,
          mask,
          reason: '$name should set exactly its own mask',
        );
      }
    });

    test('supports diagonals', () {
      notifier.setXInputDpad(true, true, false, false);

      expect(notifier.state.xinputDpadUp, isTrue);
      expect(notifier.state.xinputDpadRight, isTrue);
      expect(notifier.state.xinputDpadDown, isFalse);
      expect(notifier.state.xinputDpadLeft, isFalse);
    });

    test('releases all directions', () {
      notifier.setXInputDpad(true, true, true, true);
      notifier.setXInputDpad(false, false, false, false);

      expect(notifier.state.xinputDpadUp, isFalse);
      expect(notifier.state.xinputDpadRight, isFalse);
      expect(notifier.state.xinputDpadDown, isFalse);
      expect(notifier.state.xinputDpadLeft, isFalse);
      expect(notifier.state.xinputState.buttons, 0);
    });

    test('does not clobber unrelated buttons', () {
      notifier.setXInputA(true);
      notifier.setXInputDpad(true, false, false, false);

      expect(notifier.state.xinputA, isTrue);
      expect(notifier.state.xinputDpadUp, isTrue);
    });
  });

  group('setXInput thumbs', () {
    test('right thumb updates only the right thumb', () {
      notifier.setXInputLeftThumb(0.1, 0.2);
      notifier.setXInputRightThumb(0.3, -0.4);

      expect(notifier.state.xinputLeftThumbNormalized, const Offset(0.1, 0.2));
      expect(
        notifier.state.xinputRightThumbNormalized,
        const Offset(0.3, -0.4),
      );
    });

    test('left thumb updates only the left thumb', () {
      notifier.setXInputRightThumb(0.3, -0.4);
      notifier.setXInputLeftThumb(0.1, 0.2);

      expect(notifier.state.xinputLeftThumbNormalized, const Offset(0.1, 0.2));
      expect(
        notifier.state.xinputRightThumbNormalized,
        const Offset(0.3, -0.4),
      );
    });

    test('thumb values are clamped', () {
      notifier.setXInputRightThumb(2, -2);

      expect(notifier.state.xinputRightThumbNormalized, const Offset(1, -1));
    });
  });

  group('setXInput buttons', () {
    test('setXInputA sets and clears only the A mask', () {
      notifier.setXInputA(true);
      expect(notifier.state.xinputA, isTrue);
      expect(notifier.state.xinputState.buttons, xinputAMask);

      notifier.setXInputA(false);
      expect(notifier.state.xinputA, isFalse);
      expect(notifier.state.xinputState.buttons, 0);
    });

    test('each button maps to its own mask', () {
      final cases = <(String, void Function(bool), int)>[
        ('A', notifier.setXInputA, xinputAMask),
        ('B', notifier.setXInputB, xinputBMask),
        ('X', notifier.setXInputX, xinputXMask),
        ('Y', notifier.setXInputY, xinputYMask),
        ('Start', notifier.setXInputStart, xinputStartMask),
        ('Back', notifier.setXInputBack, xinputBackMask),
        ('LShoulder', notifier.setXInputLeftShoulder, xinputLeftShoulderMask),
        ('RShoulder', notifier.setXInputRightShoulder, xinputRightShoulderMask),
        ('Guide', notifier.setXInputGuide, xinputGuideMask),
      ];

      for (final (name, setter, mask) in cases) {
        notifier.setXInputDpad(false, false, false, false);
        notifier.setXInputA(false);
        notifier.setXInputB(false);
        notifier.setXInputX(false);
        notifier.setXInputY(false);
        notifier.setXInputStart(false);
        notifier.setXInputBack(false);
        notifier.setXInputLeftShoulder(false);
        notifier.setXInputRightShoulder(false);
        notifier.setXInputGuide(false);

        setter(true);

        expect(
          notifier.state.xinputState.buttons,
          mask,
          reason: '$name should set exactly its own mask',
        );
      }
    });
  });
}
