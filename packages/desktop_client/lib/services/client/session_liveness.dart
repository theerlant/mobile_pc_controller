/// Tracks inbound traffic for one session.
///
/// The client owns the watchdog timer; this class only answers whether the
/// peer has been heard from recently.
final class SessionLiveness {
  DateTime? _lastAliveAt;

  DateTime? get lastAliveAt => _lastAliveAt;

  void reset() => _lastAliveAt = null;

  void markAlive(DateTime now) => _lastAliveAt = now;

  bool isExpired(DateTime now, Duration timeout) {
    final last = _lastAliveAt;
    return last != null && now.difference(last) > timeout;
  }
}
