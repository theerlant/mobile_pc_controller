import 'package:core/utils/latency_window.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LatencyWindow', () {
    test('empty window has null mean and zero count', () {
      final window = LatencyWindow();
      expect(window.mean, isNull);
      expect(window.count, 0);
    });

    test('mean averages held samples', () {
      final window = LatencyWindow(5);
      window.add(100);
      window.add(200);
      window.add(300);
      expect(window.count, 3);
      expect(window.mean, 200);
    });

    test('evicts oldest beyond capacity', () {
      final window = LatencyWindow(3);
      window.add(100);
      window.add(200);
      window.add(300);
      window.add(400);
      expect(window.count, 3);
      expect(window.samples, [200, 300, 400]);
      expect(window.mean, 300);
    });

    test('clear empties the window', () {
      final window = LatencyWindow();
      window.add(100);
      window.clear();
      expect(window.mean, isNull);
      expect(window.count, 0);
    });

    test('rejects capacity below one', () {
      expect(() => LatencyWindow(0), throwsArgumentError);
    });
  });
}
