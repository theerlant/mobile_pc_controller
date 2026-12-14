import 'package:core/controller_state/controller_state.dart';
import 'package:core/controller_state/controller_state_notifier.dart';
import 'package:core/controller_state/controller_state_xinput_helper.dart';
import 'package:flutter/material.dart';
import 'package:mobile_client/components/aspect_ratio_limiter.dart';
import 'package:mobile_client/domain/layouts/entities/control_layout.dart';
import 'package:mobile_client/screens/controller_screen/control_unit_builder.dart';
import 'package:ui/ui.dart';

class ControllerScreen extends StatefulWidget {
  const new({super.key, required this.controllerState, required this.layout});

  /// Shared with [Server]: every pad change notifies the server, which
  /// streams the resulting state to the desktop.
  final ControllerStateNotifier controllerState;

  final ControlLayout layout;

  @override
  State<ControllerScreen> createState() => _ControllerScreenState();
}

class _ControllerScreenState extends State<ControllerScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: AspectRatioLimiter(
          min: 1,
          max: 2.3,
          showBorder: true,
          child: LayoutBuilder(
            builder: (context, constraint) => Stack(
              children: [
                ...widget.layout.controls
                    .map(
                      (unit) => controlUnitBuilder(
                        widget.controllerState,
                        unit,
                        constraint,
                      ),
                    )
                    .nonNulls,
                // ListenableBuilder(
                //   listenable: widget.controllerState,
                //   builder: (context, child) => Positioned(
                //     top: 0,
                //     left: 0,
                //     child: ControllerStatePrettyPrint(
                //       state: widget.controllerState.state,
                //     ),
                //   ),
                // ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Semi-transparent overlay that prints [state] in the top-left corner.
class ControllerStatePrettyPrint extends StatelessWidget {
  const new({super.key, required this.state});

  final ControllerState state;

  @override
  Widget build(BuildContext context) {
    final dpadString =
        (state.xinputDpadUp ? "Up" : "") +
        (state.xinputDpadDown ? "Down" : "") +
        (state.xinputDpadLeft ? "Left" : "") +
        (state.xinputDpadRight ? "Right" : "");

    return Container(
      padding: AppSpacings.edgeInsetsRegular,
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.85),
        borderRadius: AppBorders.radiusLarge,
        border: AppBorders.cardBorder,
      ),
      child: Text(
        """
XINPUT
DPAD: ${dpadString != "" ? dpadString : "Neutral"}
LEFT THUMB: ${state.xinputLeftThumbNormalized} ${state.xinputLThumb ? "Pressed" : ""} 
RIGHT THUMB: ${state.xinputRightThumbNormalized}  ${state.xinputRThumb ? "Pressed" : ""} 
LEFT TRIGGER: ${state.xinputLeftTrigger}
LEFT SHOULDER: ${state.xinputLeftShoulder}
RIGHT TRIGGER: ${state.xinputRightTrigger}
RIGHT SHOULDER: ${state.xinputRightShoulder}
HOME: ${state.xinputGuide}
START: ${state.xinputStart}
BACK: ${state.xinputBack}
X{${state.xinputX}} Y{${state.xinputY}} B{${state.xinputB}} A{${state.xinputA}}
""",
        style: const TextStyle(
          fontFamily: 'monospace',
          fontSize: 12.0,
          height: 1.5,
          color: AppColors.labelText,
        ),
      ),
    );
  }
}
