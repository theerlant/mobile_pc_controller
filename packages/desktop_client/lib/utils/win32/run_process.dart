import 'dart:ffi';
import 'dart:isolate';

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

/// Run an executable
bool runProcess(
  String executable, {
  bool asAdmin = false,
  String? parameters,
  String? workingDirectory,
}) {
  return using<bool>((arena) {
    final result = ShellExecute(
      null,
      asAdmin ? arena.pcwstr('runas') : null,
      arena.pcwstr(executable),
      parameters == null ? null : arena.pcwstr(parameters),
      workingDirectory == null ? null : arena.pcwstr(workingDirectory),
      SW_SHOWNORMAL,
    );

    // ShellExecute returns a value > 32 on success. Values <= 32 are
    // Windows error codes (e.g. 5 = ERROR_ACCESS_DENIED when the user
    // cancels the UAC prompt). HINSTANCE wraps a native pointer, so we
    // compare its raw address.
    return result.address > 32;
  });
}

// ignore: constant_identifier_names
const SEE_MASK_NOCLOSEPROCESS = 0x00000040;

/// Run an executable and return the handle
HANDLE runProcessHandle(
  String executable, {
  bool asAdmin = false,
  String? parameters,
  String? workingDirectory,
  bool showWindow = true,
}) {
  return using<HANDLE>((arena) {
    // Register the struct to the arena so it is freed automatically when the block exits
    final pSei = arena.using(calloc<SHELLEXECUTEINFO>(), calloc.free);

    pSei.ref.cbSize = sizeOf<SHELLEXECUTEINFO>();
    pSei.ref.fMask = SEE_MASK_NOCLOSEPROCESS;
    pSei.ref.hwnd = nullptr as HWND;
    pSei.ref.lpVerb = asAdmin ? arena.pwstr('runas') : nullptr as PWSTR;
    pSei.ref.lpFile = arena.pwstr(executable);
    pSei.ref.lpParameters = parameters == null
        ? nullptr as PWSTR
        : arena.pwstr(parameters);
    pSei.ref.lpDirectory = workingDirectory == null
        ? nullptr as PWSTR
        : arena.pwstr(workingDirectory);
    pSei.ref.nShow = showWindow ? SW_SHOW : SW_HIDE;

    final execResult = ShellExecuteEx(pSei);

    if (!execResult.value) {
      throw RunAsAdminException(execResult.error.code);
    }

    if (pSei.ref.hProcess.isNull) {
      // Handle edge case where ShellExecuteEx succeeds but yields no process handle
      throw RunAsAdminException(-1);
    }

    // Safely returns the handle value out of the scope before the arena tears down pSei
    return pSei.ref.hProcess;
  });
}

/// Runs [executable] and waits for it to exit, returning its exit code.
///
/// When [asAdmin] is true the process is started through the UAC `runas` verb,
/// so Windows shows a consent prompt. If the user cancels the prompt, a
/// [RunAsAdminException] with error code 1223 (`ERROR_CANCELLED`) is thrown.
///
/// [showWindow] controls whether the child window is visible. Console tools
/// such as `vJoyConfig.exe` should pass `false` to avoid a console flash.
///
/// The blocking Win32 call runs on a background isolate so the caller's UI
/// stays responsive while the UAC prompt is open.
Future<int> runProcessAndWait(
  String executable, {
  bool asAdmin = false,
  String? parameters,
  String? workingDirectory,
  bool showWindow = true,
  Duration timeout = const Duration(minutes: 2),
}) {
  return Isolate.run(
    () => _runProcessAndWaitSync(
      executable: executable,
      asAdmin: asAdmin,
      parameters: parameters,
      workingDirectory: workingDirectory,
      showWindow: showWindow,
      timeoutMs: timeout.inMilliseconds,
    ),
  );
}

int _runProcessAndWaitSync({
  required String executable,
  required bool asAdmin,
  required String? parameters,
  required String? workingDirectory,
  required bool showWindow,
  required int timeoutMs,
}) {
  final handle = runProcessHandle(
    executable,
    asAdmin: asAdmin,
    parameters: parameters,
    workingDirectory: workingDirectory,
    showWindow: showWindow,
  );

  try {
    final wait = WaitForSingleObject(handle, timeoutMs);
    if (wait.value == WAIT_TIMEOUT) {
      throw ProcessTimeoutException(executable, timeoutMs);
    }
    if (wait.value != WAIT_OBJECT_0) {
      throw RunAsAdminException(wait.error.code);
    }

    final exitCode = calloc<Uint32>();
    try {
      final result = GetExitCodeProcess(handle, exitCode);
      if (!result.value) {
        throw RunAsAdminException(result.error.code);
      }
      return exitCode.value;
    } finally {
      calloc.free(exitCode);
    }
  } finally {
    CloseHandle(handle);
  }
}

class RunAsAdminException implements Exception {
  final int errorCode;
  RunAsAdminException(this.errorCode);

  /// `ERROR_CANCELLED`: the user dismissed the UAC prompt.
  bool get isCancelled => errorCode == 1223;

  @override
  String toString() => 'RunAsAdminException fails with error: $errorCode';
}

class ProcessTimeoutException implements Exception {
  final String executable;
  final int timeoutMs;

  ProcessTimeoutException(this.executable, this.timeoutMs);

  @override
  String toString() =>
      'ProcessTimeoutException: "$executable" did not exit within '
      '${timeoutMs}ms';
}
