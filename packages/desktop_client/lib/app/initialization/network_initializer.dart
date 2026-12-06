import 'dart:io';

import 'package:desktop_client/services/client.dart';
import 'package:desktop_client/services/controller_service.dart';
import 'package:desktop_client/services/virtual_controller_output.dart';
import 'package:flutter/foundation.dart';

enum NetworkStatus { pending, initializing, success, failed }

/// Creates the desktop client, forwards controller state to [output], and
/// discovers the interfaces shown to the user.
final class NetworkInitializer {
  NetworkInitializer(this._output, {required this.deviceName});

  final VirtualControllerOutput _output;
  final String deviceName;

  Client? _client;
  ControllerService? _controller;
  List<NetworkInterface> _interfaces = const [];
  NetworkStatus _status = NetworkStatus.pending;
  Object? _error;

  Client? get client => _client;
  ControllerService? get controller => _controller;
  List<NetworkInterface> get interfaces => _interfaces;
  NetworkStatus get status => _status;
  Object? get error => _error;
  bool get isReady => _status == NetworkStatus.success;

  Future<bool> initialize() async {
    if (isReady) return true;

    _status = NetworkStatus.initializing;
    _error = null;

    try {
      final client = await Client.create(deviceName: deviceName);
      _client = client;

      final controller = ControllerService(client)..start();
      _controller = controller;

      controller.onState = _output.apply;
      client.onDisconnected = (_) => _output.reset();
      client.startBroadcasting();

      _interfaces = await NetworkInterface.list(includeLoopback: false);

      _status = NetworkStatus.success;
      return true;
    } catch (error, stackTrace) {
      debugPrint('Networking initialization failed: $error\n$stackTrace');
      _error = error;

      await dispose();

      _status = NetworkStatus.failed;
      return false;
    }
  }

  Future<void> dispose() async {
    final controller = _controller;
    _controller = null;

    try {
      controller?.dispose();
    } catch (_) {}

    final client = _client;
    _client = null;

    try {
      client?.stopBroadcasting();
    } catch (_) {}
    try {
      client?.dispose();
    } catch (_) {}

    _interfaces = const [];
    _status = NetworkStatus.pending;
  }
}
