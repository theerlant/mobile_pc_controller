/// Rolling window that averages recent latency samples.
///
/// Keeps the newest [capacity] samples; [mean] is the integer mean, `null`
/// when empty. Both apps use this so a connect-time burst plus steady-state
/// probes read as one stable number instead of jittering per packet.
class LatencyWindow {
  final int capacity;
  final List<int> _samples = [];

  LatencyWindow([this.capacity = 5]) {
    if (capacity < 1) {
      throw ArgumentError.value(capacity, 'capacity', 'must be >= 1');
    }
  }

  /// Number of samples currently held (up to [capacity]).
  int get count => _samples.length;

  /// Integer mean of held samples, `null` when empty.
  int? get mean {
    if (_samples.isEmpty) return null;
    var sum = 0;
    for (final s in _samples) {
      sum += s;
    }
    return sum ~/ _samples.length;
  }

  /// Newest samples first, for debugging.
  List<int> get samples => List.of(_samples);

  /// Record [sampleUs]; evicts the oldest beyond [capacity].
  void add(int sampleUs) {
    _samples.add(sampleUs);
    while (_samples.length > capacity) {
      _samples.removeAt(0);
    }
  }

  void clear() => _samples.clear();
}
