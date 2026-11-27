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
                ListenableBuilder(
                  listenable: widget.controllerState,
                  builder: (context, child) => Positioned(
                    top: 0,
                    left: 0,
                    child: ControllerStatePrettyPrint(
                      state: widget.controllerState.state,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  // @override
  // Widget build(BuildContext context) {
  //   return Stack(
  //     alignment: .center,
  //     children: [
  //       /// DPAD
  //       Positioned(
  //         bottom: 50,
  //         left: 300,
  //         child: DpadControl(onSeparatedUpdate: _stateNotifier.setXInputDpad),
  //       ),

  //       /// LTHUMB
  //       Positioned(
  //         left: 150,
  //         bottom: 250,
  //         child: ThumbstickControl(
  //           onStickUpdate: _stateNotifier.setXInputLeftThumb,
  //         ),
  //       ),

  //       /// RTHUMB
  //       Positioned(
  //         right: 300,
  //         bottom: 50,
  //         child: ThumbstickControl(
  //           onStickUpdate: _stateNotifier.setXInputRightThumb,
  //         ),
  //       ),

  //       /// HOME OR GUIDE
  //       Positioned(
  //         bottom: 100,
  //         child: ButtonControl(
  //           shape: .hexagon,
  //           onStateChanged: _stateNotifier.setXInputGuide,
  //           child: Icon(PhosphorIconsRegular.house, size: 32),
  //         ),
  //       ),

  //       /// BACK BUTTON
  //       Positioned(
  //         top: 300,
  //         left: 500,
  //         child: ButtonControl(
  //           shape: .hexagon,
  //           onStateChanged: _stateNotifier.setXInputBack,
  //           child: Icon(PhosphorIconsRegular.pictureInpicture, size: 32),
  //         ),
  //       ),

  //       /// START BUTTON
  //       Positioned(
  //         top: 300,
  //         right: 500,
  //         child: ButtonControl(
  //           shape: .hexagon,
  //           onStateChanged: _stateNotifier.setXInputStart,
  //           child: Icon(PhosphorIconsRegular.list, size: 32),
  //         ),
  //       ),

  //       /*
  //       LEFT BUTTON & TRIGGER
  //       */
  //       Positioned(
  //         top: 50,
  //         left: 300,
  //         child: ButtonControl(
  //           shape: .bean,
  //           onStateChanged: (state) =>
  //               _stateNotifier.setXInputLeftTrigger(state ? 1.0 : 0.0),
  //           child: BodyText.large("LT"),
  //         ),
  //       ),
  //       Positioned(
  //         top: 135,
  //         left: 315,
  //         child: ButtonControl(
  //           shape: .bean,
  //           dimension: 60,
  //           onStateChanged: _stateNotifier.setXInputLeftShoulder,
  //           child: BodyText.large("LS"),
  //         ),
  //       ),

  //       /*
  //       RIGHT BUTTON & TRIGGER
  //       */
  //       Positioned(
  //         top: 50,
  //         right: 300,
  //         child: ButtonControl(
  //           shape: .bean,
  //           onStateChanged: (state) =>
  //               _stateNotifier.setXInputRightTrigger(state ? 1.0 : 0.0),
  //           child: BodyText.large("RT"),
  //         ),
  //       ),
  //       Positioned(
  //         top: 135,
  //         right: 315,
  //         child: ButtonControl(
  //           shape: .bean,
  //           dimension: 60,
  //           onStateChanged: _stateNotifier.setXInputRightShoulder,
  //           child: BodyText.large("RS"),
  //         ),
  //       ),

  //       /// STEER
  //       Positioned(
  //         bottom: 50,
  //         left: 50,
  //         child: SteerControl(
  //           dimension: 140,
  //           maxRotationDegrees: 810,
  //           centerSpeedDegreesPerSecond: 270,
  //           onChanged: (value) =>
  //               _stateNotifier.setGenericAxisNormalized(x: value),
  //         ),
  //       ),

  //       /// State Debugging
  //       Positioned(
  //         top: 0,
  //         left: 0,
  //         child: SafeArea(
  //           minimum: AppSpacings.edgeInsetsLarge,
  //           child: IgnorePointer(
  //             child: ListenableBuilder(
  //               listenable: _stateNotifier,
  //               builder: (context, child) =>
  //                   ControllerStatePrettyPrint(state: _stateNotifier.state),
  //             ),
  //           ),
  //         ),
  //       ),
  //     ],
  //   );
  // }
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
