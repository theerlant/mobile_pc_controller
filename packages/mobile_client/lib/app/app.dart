import 'package:flutter/material.dart';
import 'package:mobile_client/controller/layouts/layouts_controller.dart';
import 'package:mobile_client/data/layouts/layouts_repository_impl.dart';
import 'package:mobile_client/domain/layouts/i_layouts_repository.dart';
import 'package:mobile_client/domain/layouts/layouts_dependencies.dart';
import 'package:mobile_client/domain/layouts/layouts_scope.dart';
import 'package:mobile_client/screens/home_screen/home_screen.dart';
import 'package:mobile_client/screens/permission_gate.dart';
import 'package:ui/ui.dart';

/// App shell shown once [AppServices] are ready.
class App extends StatefulWidget {
  const App({super.key});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  late final ILayoutsRepository repository;
  late final LayoutsDependencies dependencies;
  late final LayoutsController controller;

  @override
  void initState() {
    super.initState();

    repository = LayoutsRepositoryImpl();
    dependencies = LayoutsDependencies(repository);
    controller = LayoutsController(dependencies);

    controller.load();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutsScope(
      dependencies: dependencies,
      controller: controller,
      child: MaterialApp(
        themeMode: ThemeMode.dark,
        darkTheme: AppTheme.darkTheme,
        home: const Scaffold(
          backgroundColor: AppColors.background,
          body: PermissionGate(child: HomeScreen()),
        ),
      ),
    );
  }
}
