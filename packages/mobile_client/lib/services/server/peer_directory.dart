import 'dart:io';

import 'package:mobile_client/services/server/discovered_peer.dart';

/// Recently seen desktops, keyed by device id.
///
/// Holds no timers and no socket: the server owns the sweep cadence and turns
/// [removeStale] results into `onLost` callbacks.
final class PeerDirectory {
  final Map<int, DiscoveredPeer> _peers = {};

  /// Snapshot of known desktops, most recently seen first.
  List<DiscoveredPeer> get snapshot {
    final peers = _peers.values.toList()
      ..sort((a, b) => b.lastSeen.compareTo(a.lastSeen));
    return peers;
  }

  DiscoveredPeer? operator [](int deviceId) => _peers[deviceId];

  bool contains(int deviceId) => _peers.containsKey(deviceId);

  DiscoveredPeer? byEndpoint(InternetAddress address, int port) {
    for (final peer in _peers.values) {
      if (peer.port == port && peer.address.address == address.address) {
        return peer;
      }
    }
    return null;
  }

  /// Record [peer], replacing the previous entry for the same id.
  ///
  /// Returns `true` when this id was not known before.
  bool upsert(DiscoveredPeer peer) {
    final isNew = !_peers.containsKey(peer.deviceId);
    _peers[peer.deviceId] = peer;
    return isNew;
  }

  void clear() => _peers.clear();

  /// Drop entries not seen for longer than [timeout] and return their ids.
  ///
  /// [keepDeviceId] is never removed: an established session is governed by
  /// its own liveness watchdog, not by broadcast presence.
  List<int> removeStale(DateTime now, Duration timeout, {int? keepDeviceId}) {
    final stale = <int>[];
    for (final entry in _peers.entries) {
      if (entry.key == keepDeviceId) continue;
      if (now.difference(entry.value.lastSeen) > timeout) {
        stale.add(entry.key);
      }
    }
    for (final id in stale) {
      _peers.remove(id);
    }
    return stale;
  }
}
