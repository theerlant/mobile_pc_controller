/// Tracks inbound traffic for one session.
///
/// The server owns the timers; this class only answers whether the peer has
/// been heard from recently and keeps the clock-offset value sent back to the
/// desktop for its latency display.
final class SessionLiveness {
  DateTime? _lastAliveAt;
  int _clockOffsetUs = 0;

  DateTime? get lastAliveAt => _lastAliveAt;

  /// `desktopClock - mobileClock`, used only when answering probes.
  int get clockOffsetUs => _clockOffsetUs;

  void reset() {
    _lastAliveAt = null;
    _clockOffsetUs = 0;
  }

  void markAlive(DateTime now) => _lastAliveAt = now;

  bool isExpired(DateTime now, Duration timeout) {
    final last = _lastAliveAt;
    return last != null && now.difference(last) > timeout;
  }

  void recordPong({
    required int tSendUs,
    required int tRecvUs,
    required DateTime now,
  }) {
    _lastAliveAt = now;
    _clockOffsetUs = tRecvUs - ((tSendUs + now.microsecondsSinceEpoch) ~/ 2);
  }
}
