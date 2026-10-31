import 'package:desktop_client/services/client/one_way_latency.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OneWayLatency', () {
    test('starts empty', () {
      final latency = OneWayLatency();

      expect(latency.mean, isNull);
      expect(latency.sampleCount, 0);
    });

    test('averages the newest samples only', () {
      final latency = OneWayLatency(capacity: 3);

      latency.add(1000);
      latency.add(3000);
      expect(latency.mean, 2000);

      latency.add(5000);
      expect(latency.mean, 3000);

      latency.add(7000);
      expect(latency.mean, 5000);
      expect(latency.sampleCount, 3);
    });

    test('clamps negative samples to zero', () {
      final latency = OneWayLatency(capacity: 2);

      expect(latency.add(-500), 0);
      expect(latency.add(2000), 1000);
    });

    test('clear drops every sample', () {
      final latency = OneWayLatency()
        ..add(1000)
        ..add(2000);

      latency.clear();

      expect(latency.mean, isNull);
      expect(latency.sampleCount, 0);
    });
  });
}
