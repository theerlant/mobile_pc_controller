import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_client/app/app_services_scope.dart';
import 'package:mobile_client/controller/layouts/layouts_state.dart';
import 'package:mobile_client/domain/layouts/layouts_scope.dart';
import 'package:mobile_client/screens/controller_screen/controller_screen.dart';
import 'package:mobile_client/screens/home_screen/home_screen.dart';
import 'package:mobile_client/screens/permission_gate.dart';

final appRouter = GoRouter(
  initialLocation: "/controller/generic_steer",
  routes: [
    ShellRoute(
      routes: [
        GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
        GoRoute(
          path: '/controller/:layoutId',
          builder: (context, state) {
            final layoutId = state.pathParameters["layoutId"];
            final layouts = LayoutsScope.of(context);

            final layout = layoutId == null
                ? null
                : layouts.getLayoutById(layoutId);

            if (layout == null) {
              // Layouts are loaded asynchronously by the app: wait for them
              // before deciding that the id does not exist.
              if (layouts.state is LayoutsLoading) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator.adaptive()),
                );
              }

              // Unknown layout: fall back to the layout selection screen.
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (context.mounted) context.go("/");
              });

              return const SizedBox.shrink();
            } else {
              return ControllerScreen(
                controllerState: AppServicesScope.of(context).controllerState,
                layout: layout,
              );
            }
          },
        ),
      ],
      builder: (context, state, child) => PermissionGate(child: child),
    ),
  ],
);
