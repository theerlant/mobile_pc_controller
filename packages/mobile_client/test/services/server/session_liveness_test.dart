import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_client/services/server/session_liveness.dart';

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

    test('a pong refreshes liveness and updates the clock offset', () {
      final liveness = SessionLiveness();
      final now = DateTime(2026);
      final mobileNow = now.microsecondsSinceEpoch;

      // Ping left 2ms ago; the desktop received it at the midpoint and its
      // clock runs 1234us ahead of ours.
      final tSendUs = mobileNow - 2000;
      final tRecvUs = mobileNow - 1000 + 1234;

      liveness.recordPong(tSendUs: tSendUs, tRecvUs: tRecvUs, now: now);

      expect(liveness.lastAliveAt, now);
      expect(liveness.clockOffsetUs, 1234);
    });

    test('reset clears activity and the offset', () {
      final liveness = SessionLiveness()
        ..recordPong(tSendUs: 900, tRecvUs: 5000, now: DateTime(2026));

      liveness.reset();

      expect(liveness.lastAliveAt, isNull);
      expect(liveness.clockOffsetUs, 0);
    });
  });
}
