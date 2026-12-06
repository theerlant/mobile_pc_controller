import 'package:desktop_client/app/app_root_provider.dart';
import 'package:desktop_client/screens/main_screen/components/connecting_device_identifier.dart';
import 'package:flutter/material.dart';
import 'package:ui/ui.dart';

/// Shown after Match was tapped while the mobile's verdict is awaited.
class ConnectionConnecting extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = AppRootProvider.of(context);
    if (provider == null) return const SizedBox.shrink();

    return ListenableBuilder(
      listenable: provider.client,
      builder: (context, _) {
        final pending = provider.client.pendingRequest;
        return Center(
          child: Column(
            children: [
              const SlowLoadingBar(),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: AppSpacings.paddingMedium,
                  children: [
                    const BodyText.large("Connecting to:"),
                    ConnectingDeviceIdentifier(
                      pending?.mobileDeviceName ?? '…',
                      pending != null ? pending.address.address : '…',
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
