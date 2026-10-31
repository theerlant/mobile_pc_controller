/// Immutable tuning for `Client`.
final class ClientConfig {
  const ClientConfig({
    this.broadcastInterval = const Duration(seconds: 2),
    this.pendingTimeout = const Duration(minutes: 2),
    this.heartbeatTimeout = const Duration(seconds: 5),
    this.watchdogInterval = const Duration(seconds: 1),
    this.latencyWindowSize = 5,
  });

  /// Cadence of the discovery broadcasts while presence is active.
  final Duration broadcastInterval;

  /// How long an unanswered pairing request stays pending before it is
  /// auto-denied.
  final Duration pendingTimeout;

  /// How long the session may go without inbound traffic before dropping.
  final Duration heartbeatTimeout;

  /// Cadence of the session liveness check.
  final Duration watchdogInterval;

  /// Number of one-way latency probes averaged into the displayed estimate.
  final int latencyWindowSize;

  void validate() {
    _requirePositive(broadcastInterval, 'broadcastInterval');
    _requirePositive(pendingTimeout, 'pendingTimeout');
    _requirePositive(heartbeatTimeout, 'heartbeatTimeout');
    _requirePositive(watchdogInterval, 'watchdogInterval');
    if (watchdogInterval > heartbeatTimeout) {
      throw ArgumentError.value(
        watchdogInterval,
        'watchdogInterval',
        'must not exceed heartbeatTimeout',
      );
    }
    if (latencyWindowSize < 1) {
      throw ArgumentError.value(
        latencyWindowSize,
        'latencyWindowSize',
        'must be >= 1',
      );
    }
  }

  static void _requirePositive(Duration value, String name) {
    if (value <= Duration.zero) {
      throw ArgumentError.value(value, name, 'must be > 0');
    }
  }
}
