import 'package:core/utils/latency_window.dart';

/// Rolling feeder→desktop latency estimate.
///
/// Wraps [LatencyWindow] so the transport does not deal with sample storage:
/// the newest [LatencyWindow.capacity] probes are averaged, and negative
/// samples (clock skew) clamp to zero.
final class OneWayLatency {
  OneWayLatency({int capacity = 5}) : _window = LatencyWindow(capacity);

  final LatencyWindow _window;

  /// Current estimate in microseconds, `null` before the first probe.
  int? get mean => _window.mean;

  /// Number of probes currently averaged.
  int get sampleCount => _window.count;

  /// Record [sampleUs] and return the new estimate.
  int? add(int sampleUs) {
    _window.add(sampleUs < 0 ? 0 : sampleUs);
    return _window.mean;
  }

  void clear() => _window.clear();
}
