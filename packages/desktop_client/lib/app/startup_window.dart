import 'package:flutter/material.dart';
import 'package:ui/ui.dart';

enum ServiceState { pending, initializing, success, failed }

class StartupWindow extends StatelessWidget {
  const StartupWindow({
    super.key,
    required this.viGemState,
    required this.vJoyState,
    required this.networkState,
    this.viGemError,
    this.vJoyError,
    this.networkError,
    this.onRetry,
  });

  final ServiceState viGemState;
  final ServiceState vJoyState;
  final ServiceState networkState;

  final Object? viGemError;
  final Object? vJoyError;
  final Object? networkError;

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final hasFailure =
        viGemState == ServiceState.failed ||
        vJoyState == ServiceState.failed ||
        networkState == ServiceState.failed;

    return Scaffold(
      body: Center(
        child: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Starting Absolute PCController',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  'The main window opens when all services are ready.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                _ServiceStatusRow(
                  label: 'ViGEmBus / Xbox 360 pad',
                  state: viGemState,
                  error: viGemError,
                ),
                const Divider(),
                _ServiceStatusRow(
                  label: 'vJoy',
                  state: vJoyState,
                  error: vJoyError,
                ),
                const Divider(),
                _ServiceStatusRow(
                  label: 'Networking',
                  state: networkState,
                  error: networkError,
                ),
                if (hasFailure) ...[
                  const SizedBox(height: 24),
                  FilledButton(onPressed: onRetry, child: const Text('Retry')),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ServiceStatusRow extends StatelessWidget {
  const _ServiceStatusRow({
    required this.label,
    required this.state,
    this.error,
  });

  final String label;
  final ServiceState state;
  final Object? error;

  @override
  Widget build(BuildContext context) {
    final color = switch (state) {
      ServiceState.pending => AppColors.labelText,
      ServiceState.initializing => AppColors.primaryBrighter,
      ServiceState.success => AppColors.success,
      ServiceState.failed => AppColors.danger,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: switch (state) {
              ServiceState.pending => Icon(Icons.schedule, color: color),
              ServiceState.initializing => const CircularProgressIndicator(
                strokeWidth: 2,
              ),
              ServiceState.success => Icon(Icons.check_circle, color: color),
              ServiceState.failed => Icon(Icons.error, color: color),
            },
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.titleMedium),
                Text(_stateLabel(state), style: TextStyle(color: color)),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      error.toString(),
                      style: const TextStyle(color: AppColors.danger),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _stateLabel(ServiceState state) {
    return switch (state) {
      ServiceState.pending => 'Waiting',
      ServiceState.initializing => 'Initializing...',
      ServiceState.success => 'Ready',
      ServiceState.failed => 'Failed',
    };
  }
}
