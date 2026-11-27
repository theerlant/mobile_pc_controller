import 'package:core/controller_state/control_target.dart';
import 'package:core/controller_state/controller_state_notifier.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_client/domain/layouts/entities/control_unit.dart';
import 'package:mobile_client/screens/controller_screen/control_unit_builder.dart';
import 'package:mobile_client/screens/controller_screen/controls/dpad_control.dart';

const _screen = BoxConstraints.tightFor(width: 400, height: 800);

DpadControlUnit _dpad({
  double dimension = 0.2,
  double xOffset = 0.5,
  double yOffset = 0.5,
  ControlAnchor xAnchor = ControlAnchor.start,
  ControlAnchor yAnchor = ControlAnchor.start,
}) {
  return DpadControlUnit(
    id: "dpad",
    dimension: dimension,
    target: XInputDpadTarget(),
    xOffset: xOffset,
    yOffset: yOffset,
    xAnchor: xAnchor,
    yAnchor: yAnchor,
  );
}

Positioned _build(ControlUnit unit, {BoxConstraints constraint = _screen}) {
  final widget = controlUnitBuilder(
    ControllerStateNotifier(),
    unit,
    constraint,
  );

  return widget as Positioned;
}

void main() {
  group('controlUnitBuilder size', () {
    test('enforces a minimum touch-friendly size', () {
      final positioned = _build(
        _dpad(dimension: 0.01),
        constraint: const BoxConstraints.tightFor(width: 400, height: 800),
      );

      expect((positioned.child as DpadControl).size, 48.0);
    });

    test('caps the size on large screens', () {
      final positioned = _build(
        _dpad(dimension: 0.5),
        constraint: const BoxConstraints.tightFor(width: 2000, height: 1200),
      );

      expect((positioned.child as DpadControl).size, 160.0);
    });
  });

  group('controlUnitBuilder anchor', () {
    test('positions the control by its anchor point', () {
      final positioned = _build(
        _dpad(
          dimension: 0.2,
          xOffset: 1,
          yOffset: 0.5,
          xAnchor: ControlAnchor.end,
          yAnchor: ControlAnchor.start,
        ),
      );

      expect(positioned.left, 320.0);
      expect(positioned.top, 400.0);
    });

    test('keeps the control inside the screen', () {
      final positioned = _build(
        _dpad(
          dimension: 0.2,
          xOffset: 0,
          yOffset: 0,
          xAnchor: ControlAnchor.end,
          yAnchor: ControlAnchor.end,
        ),
      );

      expect(positioned.left, 0.0);
      expect(positioned.top, 0.0);
    });
  });
}
