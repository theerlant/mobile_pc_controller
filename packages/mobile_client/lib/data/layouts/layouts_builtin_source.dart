import 'package:core/controller_state/control_target.dart';
import 'package:mobile_client/domain/layouts/entities/control_layout.dart';
import 'package:mobile_client/domain/layouts/entities/control_unit.dart';

class LayoutsBuiltinSource {
  static List<ControlLayout> get() {
    return [
      ControlLayout(
        id: "xinput_controller",
        name: "Basic Controller",
        author: "Built-in",
        icon: .gameController,
        controls: [
          /// Left thumbstick
          const AnalogControlUnit(
            id: "xinput_lts",
            xTarget: XInputThumbTarget(.left, .x),
            yTarget: XInputThumbTarget(.left, .y),
            xAnchor: .start,
            yAnchor: .end,
            dimension: 0.2,
            xOffset: 0.2,
            yOffset: -0.2,
          ),

          // /// Right thumbstick
          const AnalogControlUnit(
            id: "xinput_rts",
            xTarget: XInputThumbTarget(.right, .x),
            yTarget: XInputThumbTarget(.right, .y),
            xAnchor: .end,
            yAnchor: .center,
            dimension: 0.18,
            xOffset: -0.6,
            yOffset: 0.0,
          ),

          // /// Dpad
          const DpadControlUnit(
            id: "xinput_dpad_main",
            target: XInputDpadTarget(),
            xAnchor: .start,
            yAnchor: .center,
            dimension: 0.18,
            xOffset: .6,
            yOffset: 0,
          ),

          /// LS LT
          const ButtonControlUnit(
            id: "xinput_ls",
            dimension: 0.12,
            rotation: 0,
            targetButton: XInputButtonTarget(.leftShoulder),
            toggleMode: false,
            xAnchor: .start,
            yAnchor: .start,
            xOffset: 0.3,
            yOffset: 0.6,
            textChild: "LS",
          ),
          const ButtonControlUnit(
            id: "xinput_lt",
            dimension: 0.12,
            rotation: 0,
            targetButton: XInputTriggerTarget(.left),
            toggleMode: false,
            xAnchor: .start,
            yAnchor: .start,
            xOffset: 0.3,
            yOffset: 0.2,
            shape: .bean,
            textChild: "LT",
          ),

          // // RS RT
          const ButtonControlUnit(
            id: "xinput_rs",
            dimension: 0.12,
            rotation: 0,
            targetButton: XInputButtonTarget(.rightShoulder),
            toggleMode: false,
            xAnchor: .end,
            xOffset: -0.3,
            yOffset: 0.6,
            textChild: "RS",
          ),
          const ButtonControlUnit(
            id: "xinput_rt",
            dimension: 0.12,
            rotation: 0,
            targetButton: XInputTriggerTarget(.right),
            toggleMode: false,
            xAnchor: .end,
            xOffset: -0.3,
            yOffset: 0.2,
            shape: .bean,
            textChild: "RT",
          ),

          /// Back, Start, Guide
          const ButtonGroupControlUnit(
            id: "xinput_center_controls",
            buttons: [
              ButtonGroupButtonUnit(
                targetButton: XInputButtonTarget(.back),
                textChild: "Back",
              ),
              ButtonGroupButtonUnit(
                targetButton: XInputButtonTarget(.start),
                textChild: "Start",
              ),
              ButtonGroupButtonUnit(
                targetButton: XInputButtonTarget(.guide),
                textChild: "Guide",
              ),
            ],
            toggleMode: false,
            dimension: 0.3,
            shape: .hexagon,
            xAnchor: .center,
            yAnchor: .end,
            xOffset: 0,
            yOffset: 0,
          ),

          /// XYBA
          const ButtonGroupControlUnit(
            id: "xinput_face_buttons",
            dimension: 0.26,
            buttons: [
              ButtonGroupButtonUnit(
                targetButton: XInputButtonTarget(.y),
                textChild: "Y",
              ),
              ButtonGroupButtonUnit(
                targetButton: XInputButtonTarget(.b),
                textChild: "B",
              ),
              ButtonGroupButtonUnit(
                targetButton: XInputButtonTarget(.a),
                textChild: "A",
              ),
              ButtonGroupButtonUnit(
                targetButton: XInputButtonTarget(.x),
                textChild: "X",
              ),
            ],
            toggleMode: false,
            shape: .circle,
            xAnchor: .end,
            yAnchor: .end,
            xOffset: -0.2,
            yOffset: -0.2,
          ),

          /// Thumbs Press
          const ButtonControlUnit(
            id: "xinput_rthumb",
            dimension: 0.12,
            rotation: 0,
            targetButton: XInputButtonTarget(.rightThumb),
            toggleMode: false,
            xAnchor: .center,
            xOffset: .4,
            yOffset: .2,
            textChild: "R Thumb",
          ),
          const ButtonControlUnit(
            id: "xinput_lthumb",
            dimension: 0.12,
            rotation: 0,
            targetButton: XInputButtonTarget(.leftThumb),
            toggleMode: false,
            xAnchor: .center,
            xOffset: -0.4,
            yOffset: .2,
            textChild: "L Thumb",
          ),
        ],
        builtin: true,
      ),
      ControlLayout(
        id: "generic_steer",
        name: "Steering Wheel",
        author: "Built-in",
        icon: .steeringWheel,
        controls: [
          SteerControlUnit(
            id: "steering",
            dimension: 0.25,
            maxRotationDegree: 1080,
            returnToCenter: true,
            centerDegreePerSecond: 360,
            axisTarget: XInputThumbTarget(.left, .x),
            yAnchor: .end,
            xOffset: .3,
            yOffset: -0.2,
          ),
        ],
        builtin: true,
      ),
      ControlLayout(
        id: "combo_steer",
        name: "Steering + Controller",
        icon: .car,
        author: "Built-in",
        controls: [],
        builtin: true,
      ),
    ];
  }

  /// The built-in layout with [id], or `null` if [id] is not built-in.
  ///
  /// Built-in layouts are not stored on disk, so they cannot be resolved
  /// through the repository's file lookup.
  static ControlLayout? byId(String id) {
    for (final layout in get()) {
      if (layout.id == id) return layout;
    }

    return null;
  }
}
