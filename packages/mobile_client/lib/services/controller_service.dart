import 'dart:async';

import 'package:core/controller_state/controller_state.dart';
import 'package:core/controller_state/controller_state_notifier.dart';
import 'package:mobile_client/services/server.dart';

/// Bridges the shared controller state to the network session.
///
/// Owns the [state] notifier the pad writes into and pushes every change to
/// [Server.sendState]. Also seeds the desktop with the current state when a
/// session starts and resets to neutral when it ends.
final class ControllerService {
  ControllerService(this._server, {ControllerStateNotifier? state})
    : state = state ?? ControllerStateNotifier(),
      _ownsState = state == null;

  final Server _server;
  final bool _ownsState;
  final ControllerStateNotifier state;
  bool _started = false;
  bool _connected = false;
  bool _dirty = false;
  Timer? _flushTimer;

  void start() {
    if (_started) return;
    _started = true;
    _connected = _server.isConnected;
    state.addListener(_onStateChanged);
    _server.addListener(_onServerChanged);
    if (_connected) _server.sendState(state.state);
  }

  void stop() {
    if (!_started) return;
    _started = false;
    _cancelFlush();
    state.removeListener(_onStateChanged);
    _server.removeListener(_onServerChanged);
  }

  void _onStateChanged() {
    if (!_server.isConnected) return;
    _dirty = true;
    _sendPending();
  }

  /// Send the current state, retrying at the feed rate while throttled.
  ///
  /// The server drops packets that arrive faster than [Server.rateHz]; without
  /// the retry a single button press right after connect could be lost.
  void _sendPending() {
    if (!_dirty || !_server.isConnected) return;
    if (_server.sendState(state.state)) {
      _dirty = false;
      _cancelFlush();
      return;
    }
    _flushTimer ??= Timer(
      Duration(microseconds: 1000000 ~/ _server.rateHz),
      () {
        _flushTimer = null;
        _sendPending();
      },
    );
  }

  void _onServerChanged() {
    final connected = _server.isConnected;
    if (connected == _connected) return;
    _connected = connected;

    if (connected) {
      _dirty = true;
      _sendPending();
    } else {
      _dirty = false;
      _cancelFlush();
      state.replaceState(ControllerState.neutral);
    }
  }

  void _cancelFlush() {
    _flushTimer?.cancel();
    _flushTimer = null;
  }

  void dispose() {
    stop();
    if (_ownsState) state.dispose();
  }
}
