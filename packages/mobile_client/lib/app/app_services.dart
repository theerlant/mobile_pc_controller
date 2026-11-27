import 'package:core/controller_state/controller_state_notifier.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:mobile_client/services/controller_service.dart';
import 'package:mobile_client/services/server.dart';

/// Services that live for the whole app and are created exactly once.
final class AppServices {
  AppServices({required this.server, required this.controller});

  final Server server;
  final ControllerService controller;

  /// Shared with every pad control.
  ControllerStateNotifier get controllerState => controller.state;

  /// Build every service, cleaning up what was already created if a later
  /// step fails.
  static Future<AppServices> start() async {
    final server = await Server.create(deviceName: 'My Phone');
    final controller = ControllerService(server)..start();

    try {
      // Pad controls load their sounds as soon as they mount.
      await SoLoud.instance.init(
        channels: .mono,
        bufferSize: 1024,

        lowLatency: true,
      );
      return AppServices(server: server, controller: controller);
    } catch (_) {
      controller.dispose();
      server.dispose();
      rethrow;
    }
  }
}
