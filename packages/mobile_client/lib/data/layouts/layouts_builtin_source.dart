import 'package:mobile_client/domain/layouts/entities/control_layout.dart';

class LayoutsBuiltinSource {
  static List<ControlLayout> get() {
    return [
      ControlLayout(
        id: "xinput_controller",
        name: "Basic Controller",
        author: "Built-in",
        icon: .gameController,
        controls: [],
        builtin: true,
      ),
      ControlLayout(
        id: "generic_steer",
        name: "Steering Wheel",
        author: "Built-in",
        icon: .steeringWheel,
        controls: [],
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
