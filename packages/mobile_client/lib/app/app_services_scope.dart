import 'package:flutter/widgets.dart';
import 'package:mobile_client/app/app_services.dart';

/// Exposes the app-lifetime [AppServices] to the widget tree.
///
/// [AppServices] is the single owner of the server and the shared controller
/// state; widgets read them from here instead of receiving the server through
/// constructors.
class AppServicesScope extends InheritedWidget {
  const AppServicesScope({
    super.key,
    required this.services,
    required super.child,
  });

  final AppServices services;

  /// The services above [context].
  ///
  /// A missing scope is a wiring bug, not a state to render: screens only
  /// mount below the root that creates the scope.
  static AppServices of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<AppServicesScope>();
    if (scope == null) {
      throw FlutterError(
        'No AppServicesScope found above ${context.widget.runtimeType}.',
      );
    }
    return scope.services;
  }

  @override
  bool updateShouldNotify(AppServicesScope oldWidget) =>
      services != oldWidget.services;
}
