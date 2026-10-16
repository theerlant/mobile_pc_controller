import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

/// Wraps [child] with a local-network permission notice (Android
/// `ACCESS_LOCAL_NETWORK`) that discovery and pairing run on.
///
/// Deliberately fail-open instead of a blocking gate: the runtime permission
/// only exists on API 37+, where the plugin reports it normally. On older
/// Android the plugin finds no matching manifest entry
/// (`No permissions found in manifest`) and reports denied even though LAN
/// access is always allowed there — blocking would brick the app on those
/// phones. So the app always shows; a dismissible banner offers Allow /
/// Settings only while access is actually missing.
class PermissionGate extends StatefulWidget {
  final Widget child;

  const PermissionGate({super.key, required this.child});

  @override
  State<PermissionGate> createState() => _PermissionGateState();
}

class _PermissionGateState extends State<PermissionGate> {
  bool _granted = true;
  bool _dismissed = false;
  bool _requesting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _refresh(request: true),
    );
  }

  Future<void> _refresh({required bool request}) async {
    if (_requesting) return;
    _requesting = true;

    try {
      // Bypass the runtime request for Android versions earlier than 17 (API 37)
      if (Platform.isAndroid) {
        final androidInfo = await DeviceInfoPlugin().androidInfo;
        if (androidInfo.version.sdkInt < 37) {
          if (mounted) setState(() => _granted = true);
          return;
        }
      }

      var status = await Permission.accessLocalNetwork.status;

      if (request && (status.isDenied || status.isRestricted)) {
        status = await Permission.accessLocalNetwork.request();
      }

      if (mounted) {
        setState(() {
          _granted = status.isGranted;
          // Re-show the banner when the outcome changed.
          if (!status.isGranted) _dismissed = false;
        });
      }
    } catch (_) {
      // Unknown permission on this OS version: LAN needs no runtime grant.
      if (mounted) setState(() => _granted = true);
    } finally {
      _requesting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_granted || _dismissed) return widget.child;

    return Column(
      children: [
        MaterialBanner(
          content: const Text(
            'Local network access is off, so the app may not find your PC.',
          ),
          leading: const Icon(Icons.lan),
          actions: [
            TextButton(
              onPressed: () => _refresh(request: true),
              child: const Text('ALLOW'),
            ),
            TextButton(
              onPressed: openAppSettings,
              child: const Text('SETTINGS'),
            ),
            TextButton(
              onPressed: () => setState(() => _dismissed = true),
              child: const Text('DISMISS'),
            ),
          ],
        ),
        Expanded(child: widget.child),
      ],
    );
  }
}
