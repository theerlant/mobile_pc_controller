import 'package:core/controller_state/controller_state.dart';
import 'package:core/controller_state/controller_state_notifier.dart';
import 'package:desktop_client/services/client.dart';

/// Turns inbound input into shared controller state.
///
/// Owns the [state] notifier the rest of the desktop reads (and later pushes
/// into ViGEm/vJoy). `Client` stays transport-only: this service subscribes to
/// its [Client.onState] hook and resets to neutral when the session ends.
final class ControllerService {
  ControllerService(this._client, {ControllerStateNotifier? state})
    : state = state ?? ControllerStateNotifier(),
      _ownsState = state == null;

  final Client _client;
  final bool _ownsState;
  final ControllerStateNotifier state;

  /// Fired after [state] was updated from the network.
  /// Use for side effects (e.g. pushing to ViGEm/vJoy).
  void Function(ControllerState state)? onState;

  bool _started = false;
  bool _connected = false;

  void start() {
    if (_started) return;
    _started = true;
    _connected = _client.isConnected;
    _client.onState = _apply;
    _client.addListener(_onClientChanged);
  }

  void stop() {
    if (!_started) return;
    _started = false;
    _client.onState = null;
    _client.removeListener(_onClientChanged);
  }

  void _apply(ControllerState state) {
    this.state.replaceState(state);
    onState?.call(state);
  }

  void _onClientChanged() {
    final connected = _client.isConnected;
    if (connected == _connected) return;
    _connected = connected;

    if (!connected) {
      state.replaceState(ControllerState.neutral);
    }
  }

  void dispose() {
    stop();
    if (_ownsState) state.dispose();
  }
}
