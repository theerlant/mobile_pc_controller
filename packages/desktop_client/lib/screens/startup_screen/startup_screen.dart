import 'dart:async';

import 'package:desktop_client/app/initialization/app_services.dart';
import 'package:desktop_client/app/initialization/network_initializer.dart';
import 'package:desktop_client/app/initialization/vigem_initializer.dart';
import 'package:desktop_client/app/initialization/vjoy_initializer.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_icons/phosphor_icons.dart';
import 'package:ui/ui.dart';

enum ServiceStartupState { pending, loading, finished, error }

class ServiceStartupItem extends StatelessWidget {
  const new(
    this.serviceName, {
    super.key,
    required this.state,
    this.progressDesc = "Loading",
  });

  /// Service name to show.
  final String serviceName;

  /// Detail of the startup progress, also serve as error message.
  final String progressDesc;

  /// State of the startup progress.
  final ServiceStartupState state;

  Widget _buildIcon() {
    return switch (state) {
      .pending => Padding(
        padding: AppSpacings.edgeInsetsMedium,
        child: Container(
          decoration: const BoxDecoration(
            color: AppColors.primaryBrighter,
            borderRadius: BorderRadius.all(Radius.circular(9999)),
          ),
        ),
      ),
      .loading => CircularProgressIndicator(),
      .finished => Container(
        padding: AppSpacings.edgeInsetsMedium,
        decoration: const BoxDecoration(
          color: AppColors.success,
          borderRadius: BorderRadius.all(Radius.circular(9999)),
        ),
        child: Center(child: Icon(PhosphorIconsBold.check, size: 20.0)),
      ),
      .error => Container(
        padding: AppSpacings.edgeInsetsMedium,
        decoration: const BoxDecoration(
          color: AppColors.danger,
          borderRadius: BorderRadius.all(Radius.circular(9999)),
        ),
        child: Center(child: Icon(PhosphorIconsBold.x, size: 20.0)),
      ),
    };
  }

  String _buildTitle() {
    return switch (state) {
      .pending => serviceName,
      .loading => "Initializing $serviceName",
      .error => "$serviceName failed to initialize",
      .finished => "$serviceName initialized",
    };
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: .min,
      crossAxisAlignment: .start,
      mainAxisAlignment: .start,
      children: [
        SizedBox.square(dimension: 36.0, child: _buildIcon()),
        const SizedBox(width: AppSpacings.paddingLarge),
        Expanded(
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .start,
            children: [
              BodyText.xLarge(_buildTitle()),
              Flexible(
                child: LabelText.section(
                  progressDesc,
                  color: state == .error ? AppColors.danger : null,
                  softWrap: true,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class StartupScreen extends StatelessWidget {
  const new({super.key, required this.services});

  /// Owns the services being initialized; the screen rebuilds as it reports
  /// progress.
  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: services,
      builder: (context, _) {
        final viGemState = _mapViGem(services.viGem.status);
        final vJoyState = _mapVJoy(services.vJoy.status);
        final networkState = _mapNetwork(services.network.status);

        final hasFailed =
            viGemState == .error ||
            vJoyState == .error ||
            networkState == .error;

        return Center(
          child: SizedBox(
            width: 800,
            child: Column(
              mainAxisAlignment: .center,
              crossAxisAlignment: .start,
              spacing: AppSpacings.paddingXLarge,
              children: [
                ServiceStartupItem(
                  "ViGEmBus",
                  state: viGemState,
                  progressDesc: _describe(
                    viGemState,
                    pending: "Waiting to connect to the ViGEmBus driver.",
                    loading: "Connecting to ViGEmBus API...",
                    finished: "XInput gamepad created.",
                    error: _errorText(services.viGem.error),
                  ),
                ),
                Divider(),
                ServiceStartupItem(
                  "vJoy",
                  state: vJoyState,
                  progressDesc: _describe(
                    vJoyState,
                    pending: "Waiting for the vJoy driver.",
                    loading: "Connecting to the vJoy driver...",
                    finished: "vJoy device acquired.",
                    error: _errorText(
                      services.vJoy.error,
                      fallback:
                          "vJoy driver is not found! Make sure the x64 bit "
                          "version is installed.",
                    ),
                  ),
                ),
                Divider(),
                ServiceStartupItem(
                  "UDP Socket",
                  state: networkState,
                  progressDesc: _describe(
                    networkState,
                    pending: "Waiting to open the UDP socket.",
                    loading:
                        "Opening the UDP socket and discovering "
                        "network interfaces...",
                    finished:
                        "UDP socket ready. Broadcasting to mobile devices.",
                    error: _errorText(services.network.error),
                  ),
                ),
                if (hasFailed)
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      onPressed: services.isInitializing
                          ? null
                          : () => unawaited(services.initialize()),
                      child: const Text("Retry"),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

ServiceStartupState _mapViGem(ViGemStatus status) {
  return switch (status) {
    ViGemStatus.pending => ServiceStartupState.pending,
    ViGemStatus.initializing => ServiceStartupState.loading,
    ViGemStatus.success => ServiceStartupState.finished,
    ViGemStatus.failed => ServiceStartupState.error,
  };
}

ServiceStartupState _mapVJoy(VjoyStatus status) {
  return switch (status) {
    VjoyStatus.pending => ServiceStartupState.pending,
    VjoyStatus.initializing => ServiceStartupState.loading,
    VjoyStatus.success => ServiceStartupState.finished,
    VjoyStatus.failed => ServiceStartupState.error,
  };
}

ServiceStartupState _mapNetwork(NetworkStatus status) {
  return switch (status) {
    NetworkStatus.pending => ServiceStartupState.pending,
    NetworkStatus.initializing => ServiceStartupState.loading,
    NetworkStatus.success => ServiceStartupState.finished,
    NetworkStatus.failed => ServiceStartupState.error,
  };
}

String _describe(
  ServiceStartupState state, {
  required String pending,
  required String loading,
  required String finished,
  required String error,
}) {
  return switch (state) {
    .pending => pending,
    .loading => loading,
    .finished => finished,
    .error => error,
  };
}

String _errorText(Object? error, {String fallback = "Unknown error."}) {
  if (error == null) return fallback;
  return error.toString();
}
