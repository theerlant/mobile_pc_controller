import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_client/app/app.dart';
import 'package:mobile_client/app/app_services_scope.dart';
import 'package:mobile_client/app/startup_error_app.dart';
import 'package:mobile_client/app/app_services.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Hide systemUI
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  // Force landscape orientations
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  try {
    final services = await AppServices.start();
    runApp(AppServicesScope(services: services, child: App()));
  } catch (error) {
    runApp(StartupErrorApp(error: error, onRetry: main));
  }
}
