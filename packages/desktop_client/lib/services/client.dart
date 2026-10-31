/// Desktop-side network service.
///
/// Stable import path for the UI. The implementation is split into focused
/// modules under `client/`:
///
/// * `client.dart` — façade, presence, pairing, session lifecycle
/// * `client_config.dart` — validated tuning
/// * `pending_connection.dart` — inbound request and verify state
/// * `session_liveness.dart` — inbound activity and disconnect watchdog
/// * `one_way_latency.dart` — rolling feeder→desktop latency estimate
library;

export 'client/client.dart';
