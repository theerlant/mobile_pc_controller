/// Mobile-side network service.
///
/// Stable import path for the UI. The implementation is split into focused
/// modules under `server/`:
///
/// * `server.dart` — façade, discovery, pairing, session lifecycle
/// * `server_config.dart` — validated tuning
/// * `peer_directory.dart` — discovered desktops and prune rules
/// * `pairing_session.dart` — outbound request and verify budget
/// * `session_liveness.dart` — inbound activity and disconnect watchdog
library;

export 'server/server.dart';
