import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_client/services/server/server_config.dart';

void main() {
  group('ServerConfig', () {
    test('accepts the defaults', () {
      expect(const ServerConfig().validate, returnsNormally);
    });

    test('rejects an unsupported feed rate', () {
      expect(
        () => const ServerConfig(rateHz: 240).validate(),
        throwsArgumentError,
      );
    });

    test('rejects non-positive timing', () {
      expect(
        () => const ServerConfig(ackTimeout: Duration.zero).validate(),
        throwsArgumentError,
      );
      expect(
        () => const ServerConfig(heartbeatInterval: Duration.zero).validate(),
        throwsArgumentError,
      );
      expect(
        () =>
            const ServerConfig(discoverySweepInterval: Duration.zero)
                .validate(),
        throwsArgumentError,
      );
    });

    test('requires the connection timeout to outlast the heartbeat', () {
      expect(
        () => const ServerConfig(
          heartbeatInterval: Duration(seconds: 5),
          connectionTimeout: Duration(seconds: 5),
        ).validate(),
        throwsArgumentError,
      );
    });

    test('rejects an empty attempt budget', () {
      expect(
        () => const ServerConfig(maxVerifyAttempts: 0).validate(),
        throwsArgumentError,
      );
      expect(
        () => const ServerConfig(configMaxAttempts: 0).validate(),
        throwsArgumentError,
      );
    });
  });
}
