import 'package:desktop_client/services/client/client_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ClientConfig', () {
    test('accepts the defaults', () {
      expect(const ClientConfig().validate, returnsNormally);
    });

    test('rejects non-positive timing', () {
      expect(
        () => const ClientConfig(broadcastInterval: Duration.zero).validate(),
        throwsArgumentError,
      );
      expect(
        () => const ClientConfig(pendingTimeout: Duration.zero).validate(),
        throwsArgumentError,
      );
      expect(
        () => const ClientConfig(heartbeatTimeout: Duration.zero).validate(),
        throwsArgumentError,
      );
      expect(
        () => const ClientConfig(watchdogInterval: Duration.zero).validate(),
        throwsArgumentError,
      );
    });

    test('rejects a watchdog slower than the heartbeat timeout', () {
      expect(
        () => const ClientConfig(
          heartbeatTimeout: Duration(seconds: 1),
          watchdogInterval: Duration(seconds: 2),
        ).validate(),
        throwsArgumentError,
      );
      expect(
        () => const ClientConfig(
          heartbeatTimeout: Duration(seconds: 1),
          watchdogInterval: Duration(seconds: 1),
        ).validate(),
        returnsNormally,
      );
    });

    test('rejects an empty latency window', () {
      expect(
        () => const ClientConfig(latencyWindowSize: 0).validate(),
        throwsArgumentError,
      );
    });
  });
}
