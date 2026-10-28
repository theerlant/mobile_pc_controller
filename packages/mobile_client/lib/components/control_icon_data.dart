import 'package:flutter/widgets.dart';
import 'package:mobile_client/domain/layouts/entities/control_icon.dart';
import 'package:phosphor_icons/phosphor_icons.dart';

/// Maps the document-level [ControlIcon] catalog onto the mobile client's icon
/// package.
///
/// Keeping the mapping out of the data layer is what lets `ControlIcon` stay
/// pure Dart and lets the desktop client ignore icons entirely.
extension ControlIconData on ControlIcon {
  IconData get data => switch (this) {
    ControlIcon.gameController => PhosphorIconsRegular.gameController,
    ControlIcon.steeringWheel => PhosphorIconsRegular.steeringWheel,
    ControlIcon.joystick => PhosphorIconsRegular.joystick,
    ControlIcon.car => PhosphorIconsRegular.car,
    ControlIcon.flag => PhosphorIconsRegular.flag,
    ControlIcon.flagCheckered => PhosphorIconsRegular.flagCheckered,
    ControlIcon.trophy => PhosphorIconsRegular.trophy,
    ControlIcon.target => PhosphorIconsRegular.target,
    ControlIcon.crosshair => PhosphorIconsRegular.crosshair,
    ControlIcon.fire => PhosphorIconsRegular.fire,
    ControlIcon.lightning => PhosphorIconsRegular.lightning,
    ControlIcon.circle => PhosphorIconsRegular.circle,
    ControlIcon.check => PhosphorIconsRegular.check,
    ControlIcon.close => PhosphorIconsRegular.x,
    ControlIcon.play => PhosphorIconsRegular.play,
    ControlIcon.pause => PhosphorIconsRegular.pause,
    ControlIcon.stop => PhosphorIconsRegular.stop,
    ControlIcon.plus => PhosphorIconsRegular.plus,
    ControlIcon.minus => PhosphorIconsRegular.minus,
    ControlIcon.arrowUp => PhosphorIconsRegular.arrowUp,
    ControlIcon.arrowDown => PhosphorIconsRegular.arrowDown,
    ControlIcon.arrowLeft => PhosphorIconsRegular.arrowLeft,
    ControlIcon.arrowRight => PhosphorIconsRegular.arrowRight,
    ControlIcon.caretUp => PhosphorIconsRegular.caretUp,
    ControlIcon.caretDown => PhosphorIconsRegular.caretDown,
    ControlIcon.caretLeft => PhosphorIconsRegular.caretLeft,
    ControlIcon.caretRight => PhosphorIconsRegular.caretRight,
    ControlIcon.hand => PhosphorIconsRegular.hand,
    ControlIcon.thumbsUp => PhosphorIconsRegular.thumbsUp,
    ControlIcon.speaker => PhosphorIconsRegular.speakerHigh,
    ControlIcon.microphone => PhosphorIconsRegular.microphone,
    ControlIcon.camera => PhosphorIconsRegular.videoCamera,
    ControlIcon.gear => PhosphorIconsRegular.gearSix,
  };
}
