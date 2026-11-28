import 'dart:io';

import 'package:desktop_client/utils/win32/run_process.dart';

/// Non-interactive probe: does `runProcess` (ShellExecute + runas) actually
/// elevate? Uses cmd.exe, a signed Windows binary, which auto-elevates without
/// showing a UAC consent prompt under ConsentPromptBehaviorAdmin=5.
void main() {
  final temp = Directory.systemTemp.path;
  final marker = File('$temp\\shell_execute_probe.txt');
  if (marker.existsSync()) marker.deleteSync();

  final stopwatch = Stopwatch()..start();
  final ok = runProcess(
    'cmd.exe',
    asAdmin: true,
    parameters: '/c whoami /groups > "$temp\\shell_execute_probe.txt" 2>&1',
  );
  stopwatch.stop();
  stdout.writeln('runProcess returned $ok after ${stopwatch.elapsedMilliseconds}ms');

  sleep(const Duration(seconds: 2));

  if (!marker.existsSync()) {
    stdout.writeln('Marker missing: child did not run');
    return;
  }
  final text = marker.readAsStringSync();
  final elevated =
      text.contains('High Mandatory Level') ||
      text.contains('System Mandatory Level');
  stdout.writeln('Child elevated: $elevated');
}
