import 'package:flutter/material.dart';
import 'package:mobile_client/controller/layouts/layouts_controller.dart';
import 'package:mobile_client/domain/layouts/layouts_dependencies.dart';

class LayoutsScope extends InheritedNotifier<LayoutsController> {
  const LayoutsScope({
    super.key,
    required this.dependencies,
    required LayoutsController controller,
    required super.child,
  }) : super(notifier: controller);

  final LayoutsDependencies dependencies;

  static LayoutsController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<LayoutsScope>();
    if (scope == null) throw _missingScope(context);
    return scope.notifier!;
  }

  static LayoutsDependencies dependenciesOf(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<LayoutsScope>();
    if (scope == null) throw _missingScope(context);
    return scope.dependencies;
  }

  static FlutterError _missingScope(BuildContext context) => FlutterError(
    'No LayoutsScope found above ${context.widget.runtimeType}.',
  );
}
