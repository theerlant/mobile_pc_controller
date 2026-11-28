import 'dart:ffi';
import 'dart:io';

import 'package:desktop_client/utils/win32/is_run_as_admin.dart';
import 'package:desktop_client/utils/win32/run_process.dart';
import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

/// Diagnostic probe: does ShellExecute("runas") actually elevate?
///
/// Writes whoami output to a temp file from the elevated child, then waits for
/// the process handle and prints its exit code. Also prints the caller's
/// elevation state so we can tell "no prompt because already elevated" apart
/// from "prompt suppressed / failed".
void main() {
  final temp = Directory.systemTemp.path;
  final marker = File('$temp\\uac_probe_result.txt');
  if (marker.existsSync()) marker.deleteSync();

  stdout.writeln('Caller elevated: ${isRunAsAdmin()}');
  stdout.writeln('Launching elevated cmd.exe ...');

  try {
    final handle = runProcessHandle(
      'cmd.exe',
      asAdmin: true,
      parameters: '/c whoami /groups > "$temp\\uac_probe_result.txt" 2>&1',
      showWindow: false,
    );
    stdout.writeln('ShellExecuteEx returned handle $handle');

    final wait = WaitForSingleObject(handle, 60000);
    stdout.writeln('WaitForSingleObject -> $wait');

    final exitCode = calloc<Uint32>();
    GetExitCodeProcess(handle, exitCode);
    stdout.writeln('Child exit code: ${exitCode.value}');
    calloc.free(exitCode);
    CloseHandle(handle);
  } catch (error) {
    stdout.writeln('Launch failed: $error');
  }

  stdout.writeln('Marker exists: ${marker.existsSync()}');
  if (marker.existsSync()) {
    final text = marker.readAsStringSync();
    stdout.writeln(
      'Elevated child reports High/System integrity: '
      '${text.contains('High Mandatory Level') || text.contains('System Mandatory Level')}',
    );
    stdout.writeln(text);
  }
}
