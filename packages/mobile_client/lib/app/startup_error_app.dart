import 'dart:io';

import 'package:core/udp/udp_socket.dart';
import 'package:flutter/material.dart';
import 'package:ui/ui.dart';

/// Minimal fallback UI displayed when [AppServices] fail to initialize during startup.
class StartupErrorApp extends StatefulWidget {
  const StartupErrorApp({super.key, required this.error, this.onRetry});

  final Object error;
  final VoidCallback? onRetry;

  @override
  State<StartupErrorApp> createState() => _StartupErrorAppState();

  /// Turn the most likely startup failure into something actionable.
  static String _describeBootError(Object error) {
    if (error is SocketException) {
      return 'Could not open any of the UDP ports ($defaultMobilePorts). '
          'Are other apps already using them?\n\n${error.message}';
    }
    return error.toString();
  }
}

class _StartupErrorAppState extends State<StartupErrorApp> {
  bool restarting = false;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      themeMode: ThemeMode.dark,
      darkTheme: AppTheme.darkTheme,
      home: Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: restarting
              ? CircularProgressIndicator.adaptive()
              : Padding(
                  padding: AppSpacings.edgeInsetsLarge,
                  child: Builder(
                    builder: (context) {
                      final textTheme = Theme.of(context).textTheme;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        spacing: AppSpacings.paddingMedium,
                        children: [
                          const Icon(Icons.error_outline, size: 40),
                          Text(
                            'Could not start the app',
                            style: textTheme.titleMedium,
                            textAlign: TextAlign.center,
                          ),
                          Text(
                            StartupErrorApp._describeBootError(widget.error),
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.labelText,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          if (widget.onRetry != null)
                            FilledButton(
                              onPressed: () {
                                setState(() {
                                  restarting = true;
                                });
                                widget.onRetry!();
                              },
                              child: const Text('Retry'),
                            ),
                        ],
                      );
                    },
                  ),
                ),
        ),
      ),
    );
  }
}
