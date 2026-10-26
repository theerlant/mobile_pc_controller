import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:mobile_client/screens/controller_screen/controller_screen.dart';
import 'package:mobile_client/screens/home_screen/home_screen.dart';
import 'package:mobile_client/screens/permission_gate.dart';
import 'package:mobile_client/services/server/server.dart';
import 'package:ui/ui.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Create server instance
  final server = await Server.create(port: 5000, deviceName: 'My Phone');

  // Hide systemUI
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  // Force landscape orientations
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  // Wait soloud instance init
  await SoLoud.instance.init(channels: .mono, lowLatency: true);

  runApp(AppRootProvider(server: server, child: const AppRoot()));
}

class AppRootProvider extends InheritedWidget {
  final Server server;

  const AppRootProvider({
    super.key,
    required this.server,
    required super.child,
  });

  static AppRootProvider? of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AppRootProvider>();
  }

  @override
  bool updateShouldNotify(AppRootProvider oldWidget) =>
      server != oldWidget.server;
}

class AppRoot extends StatelessWidget {
  const AppRoot({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      themeMode: .dark,
      darkTheme: AppTheme.darkTheme,
      home: const Scaffold(
        backgroundColor: AppColors.background,
        body: PermissionGate(child: ControllerScreen()),
      ),
    );
  }
}
