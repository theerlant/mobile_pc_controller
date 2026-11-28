import 'dart:ffi';
import 'dart:io';

import 'package:desktop_client/services/vjoy/vjoy.dart';
import 'package:desktop_client/utils/win32/is_run_as_admin.dart';
import 'package:desktop_client/utils/win32/run_process.dart';
import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

/// Diagnostic probe for the real vJoy elevation path.
void main() {
  final vjoy = Vjoy.fromRegistry();
  stdout.writeln('Caller elevated: ${isRunAsAdmin()}');
  stdout.writeln('dllLocation: ${vjoy.dllLocation}');
  stdout.writeln('configExePath: ${vjoy.configExePath}');
  stdout.writeln('isEnabled (before): ${vjoy.isEnabled}');

  stdout.writeln('Launching vJoyConfig.exe "enable on" elevated ...');
  try {
    final handle = runProcessHandle(
      vjoy.configExePath,
      asAdmin: true,
      parameters: 'enable on',
      workingDirectory: vjoy.dllLocation,
      showWindow: false,
    );
    stdout.writeln('ShellExecuteEx returned handle $handle');

    final wait = WaitForSingleObject(handle, 60000);
    stdout.writeln('WaitForSingleObject -> ${wait.value}');

    final exitCode = calloc<Uint32>();
    GetExitCodeProcess(handle, exitCode);
    stdout.writeln('Child exit code: ${exitCode.value}');
    calloc.free(exitCode);
    CloseHandle(handle);
  } catch (error) {
    stdout.writeln('Launch failed: $error');
  }

  stdout.writeln('isEnabled (after): ${vjoy.isEnabled}');
  final result = Process.runSync('sc.exe', ['query', 'vjoy']);
  stdout.writeln(result.stdout);
}
