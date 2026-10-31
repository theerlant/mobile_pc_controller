import 'package:mobile_client/domain/layouts/entities/control_layout.dart';

sealed class LayoutsState {
  const new();
}

final class LayoutsLoading extends LayoutsState {
  const new();
}

final class LayoutsFailed extends LayoutsState {
  const new(this.message);

  final String message;
}

final class LayoutsReady extends LayoutsState {
  const new({required this.layouts, required this.defaultLayout, this.warning});

  final List<ControlLayout> layouts;
  final ControlLayout? defaultLayout;

  final String? warning;
}
