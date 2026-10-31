import 'package:desktop_client/services/client/session_liveness.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SessionLiveness', () {
    test('starts without a signal and never expires', () {
      final liveness = SessionLiveness();
      final now = DateTime(2026);

      expect(liveness.lastAliveAt, isNull);
      expect(liveness.isExpired(now, const Duration(seconds: 5)), isFalse);
    });

    test('expires after the timeout without new activity', () {
      final liveness = SessionLiveness();
      final now = DateTime(2026);
      liveness.markAlive(now);

      expect(
        liveness.isExpired(
          now.add(const Duration(milliseconds: 4999)),
          const Duration(seconds: 5),
        ),
        isFalse,
      );
      expect(
        liveness.isExpired(
          now.add(const Duration(milliseconds: 5001)),
          const Duration(seconds: 5),
        ),
        isTrue,
      );
    });

    test('marking alive refreshes the window', () {
      final liveness = SessionLiveness();
      final now = DateTime(2026);
      liveness.markAlive(now);

      final later = now.add(const Duration(seconds: 4));
      liveness.markAlive(later);

      expect(
        liveness.isExpired(
          later.add(const Duration(seconds: 4)),
          const Duration(seconds: 5),
        ),
        isFalse,
      );
    });

    test('reset clears activity', () {
      final liveness = SessionLiveness()..markAlive(DateTime(2026));

      liveness.reset();

      expect(liveness.lastAliveAt, isNull);
    });
  });
}
