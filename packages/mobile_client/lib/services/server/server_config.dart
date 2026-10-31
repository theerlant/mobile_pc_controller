import 'package:core/network_packet/packets/config_packets.dart';

/// Immutable tuning for `Server`.
final class ServerConfig {
  const ServerConfig({
    this.ackTimeout = const Duration(seconds: 60),
    this.discoveryTimeout = const Duration(seconds: 6),
    this.discoverySweepInterval = const Duration(seconds: 1),
    this.heartbeatInterval = const Duration(seconds: 1),
    this.connectionTimeout = const Duration(seconds: 5),
    this.rateHz = 60,
    this.configRetryInterval = const Duration(milliseconds: 500),
    this.configMaxAttempts = 6,
    this.maxVerifyAttempts = 3,
  });

  /// How long a pairing request stays alive before it times out.
  final Duration ackTimeout;

  /// How long a discovered peer may stay silent before it is pruned.
  final Duration discoveryTimeout;

  /// Cadence of the stale-peer sweep.
  final Duration discoverySweepInterval;

  /// Cadence of session keepalive probes.
  final Duration heartbeatInterval;

  /// How long the session may go without inbound traffic before dropping.
  final Duration connectionTimeout;

  /// Requested feed rate in Hz. Must be one of [supportedFeedRates].
  final int rateHz;

  /// How often an unacked `ConfigPacket` is retransmitted.
  final Duration configRetryInterval;

  /// Transmits (initial + retries) allowed per rate proposal.
  final int configMaxAttempts;

  /// Code verifications allowed per pairing request.
  final int maxVerifyAttempts;

  void validate() {
    if (!isSupportedFeedRate(rateHz)) {
      throw ArgumentError.value(rateHz, 'rateHz', 'unsupported feed rate');
    }
    _requirePositive(ackTimeout, 'ackTimeout');
    _requirePositive(discoveryTimeout, 'discoveryTimeout');
    _requirePositive(discoverySweepInterval, 'discoverySweepInterval');
    _requirePositive(heartbeatInterval, 'heartbeatInterval');
    _requirePositive(connectionTimeout, 'connectionTimeout');
    _requirePositive(configRetryInterval, 'configRetryInterval');
    if (connectionTimeout <= heartbeatInterval) {
      throw ArgumentError.value(
        connectionTimeout,
        'connectionTimeout',
        'must be longer than heartbeatInterval',
      );
    }
    if (configMaxAttempts < 1) {
      throw ArgumentError.value(
        configMaxAttempts,
        'configMaxAttempts',
        'must be >= 1',
      );
    }
    if (maxVerifyAttempts < 1) {
      throw ArgumentError.value(
        maxVerifyAttempts,
        'maxVerifyAttempts',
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
