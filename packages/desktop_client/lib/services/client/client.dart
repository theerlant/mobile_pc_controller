// ignore_for_file: prefer_initializing_formals

import 'dart:async';
import 'dart:io';

import 'package:core/controller_state/controller_state.dart';
import 'package:core/network_packet/packet_buffer.dart';
import 'package:core/network_packet/packet_router.dart';
import 'package:core/network_packet/packets/broadcast_packet.dart';
import 'package:core/network_packet/packets/config_packets.dart';
import 'package:core/network_packet/packets/connect_establish_packets.dart';
import 'package:core/network_packet/packets/data_packet.dart';
import 'package:core/network_packet/packets/disconnect_packet.dart';
import 'package:core/network_packet/packets/heartbeat_packet.dart';
import 'package:core/network_packet/packets/id_conflict_packet.dart';
import 'package:core/network_packet/packets/ping_packets.dart';
import 'package:core/udp/connected_peer.dart';
import 'package:core/udp/udp_socket.dart';
import 'package:core/utils/id_generator.dart';
import 'package:core/utils/pairing.dart';
import 'package:desktop_client/services/client/client_config.dart';
import 'package:desktop_client/services/client/one_way_latency.dart';
import 'package:desktop_client/services/client/pending_connection.dart';
import 'package:desktop_client/services/client/session_liveness.dart';
import 'package:flutter/foundation.dart';

export 'client_config.dart';
export 'one_way_latency.dart';
export 'pending_connection.dart';
export 'session_liveness.dart';

/// Why an established session ended.
enum SessionEndReason { local, remote, timeout }

/// Desktop-side network client.
///
/// Transport only: owns the [UdpSocket], broadcasts presence, answers the
/// pairing handshake, negotiates the feed rate, and tracks session liveness.
/// Inbound controller state is surfaced through [onState]; `ControllerService`
/// turns it into the shared notifier and side effects.
///
/// A [ChangeNotifier]: listeners fire on connection-lifecycle changes
/// ([connectedPeer], [pendingRequest], [deviceId], [deviceName],
/// [isBroadcasting]). High-frequency input goes through [onState] instead, so
/// UI should `ListenableBuilder` on each separately.
///
/// Typical `main` flow:
/// ```dart
/// final client = await Client.create(deviceName: 'My PC');
/// client.startBroadcasting(); // mobile discovers us
/// // Show pendingRequest.compareCode, user taps Match:
/// client.acceptCompare();
/// // or reject: client.denyPendingConnection();
/// ```
class Client extends ChangeNotifier {
  Client._internal(
    this._socket,
    this.config, {
    required int deviceId,
    required String deviceName,
    Iterable<int> broadcastTargetPorts = defaultMobilePorts,
  }) : _deviceId = deviceId,
       _deviceName = deviceName,
       _broadcastTargetPorts = broadcastTargetPorts;

  final UdpSocket _socket;

  /// Tuning this client was built with.
  final ClientConfig config;

  late final _PacketRouter _router = _PacketRouter(this);

  final SessionLiveness _liveness = SessionLiveness();
  late final OneWayLatency _latency = OneWayLatency(
    capacity: config.latencyWindowSize,
  );

  int _deviceId;
  int get deviceId => _deviceId;

  String _deviceName;
  String get deviceName => _deviceName;

  /// Rename this device. While broadcasting, the new name is announced
  /// immediately so discovery lists update before the next tick.
  set deviceName(String value) => updateIdentity(deviceName: value);

  ConnectedPeer? _connectedPeer;

  /// Currently established peer, `null` when not connected.
  ConnectedPeer? get connectedPeer => _connectedPeer;

  bool get isConnected => _connectedPeer != null;

  /// Negotiated feed rate in Hz, `null` when not connected. Set by the
  /// config handshake; defaults to 60 until the feeder proposes otherwise.
  int? get feederRateHz => _connectedPeer?.rateHz;

  PendingConnection? _pendingRequest;

  /// Latest unanswered inbound request, `null` when none.
  PendingConnection? get pendingRequest => _pendingRequest;

  /// Whether a verification was submitted and the mobile's
  /// [ConnectFinalPacket] verdict is still awaited. UI uses this to show a
  /// "connecting" state between Match and session establishment.
  bool get isVerifying => _pendingRequest?.verifySent ?? false;

  /// Port the socket is bound to.
  int get port => _socket.port;

  /// Whether [startBroadcasting] is currently active.
  bool get isBroadcasting => _broadcastTimer != null;

  Duration get broadcastInterval => config.broadcastInterval;
  Duration get pendingTimeout => config.pendingTimeout;
  Duration get heartbeatTimeout => config.heartbeatTimeout;

  /// Latest feeder→desktop one-way latency in microseconds.
  int? get lastOneWayUs => _latency.mean;

  Timer? _broadcastTimer;
  Timer? _watchdogTimer;
  Timer? _pendingTimer;

  /// Target ports that discovery broadcasts are addressed to.
  Iterable<int> _broadcastTargetPorts;
  Iterable<int> get broadcastTargetPorts => _broadcastTargetPorts;

  bool _disposed = false;

  // -- UI hooks (assign from main) -----------------------------------------

  /// Fired when a [ConnectRequestPacket] targeted at [deviceId] arrives.
  /// Show the requester's name and [compareCode], then call [acceptCompare]
  /// (or [denyPendingConnection]).
  void Function(PendingConnection request)? onPendingConnection;

  /// Fired when an unanswered request expired past [ClientConfig.pendingTimeout].
  void Function()? onPendingExpired;

  /// Fired when the mobile rejected a submitted code. The request is dead;
  /// the mobile must send a fresh request to retry.
  void Function()? onCodeRejected;

  /// Fired on every ping with the fresh one-way estimate in microseconds.
  void Function(int oneWayUs)? onLatency;

  /// Fired after the mobile's [ConnectFinalPacket] accepted our verification.
  void Function(ConnectedPeer peer)? onConnected;

  /// Fired when an established session ends.
  void Function(SessionEndReason reason)? onDisconnected;

  /// Fired after an accepted [DataPacket] arrived.
  /// `ControllerService` owns the notifier and uses this hook.
  void Function(ControllerState state)? onState;

  /// Fired when [deviceId] collided and was regenerated.
  void Function(int newDeviceId)? onIdRegenerated;

  static Future<Client> create({
    int? port,
    Iterable<int> fallbackPorts = defaultDesktopPorts,
    String deviceName = "OOGA BOOGA PC",
    int? deviceId,
    ClientConfig config = const ClientConfig(),
    Iterable<int> broadcastTargetPorts = defaultMobilePorts,
  }) async {
    config.validate();

    final socket = port != null
        ? await UdpSocket.create(port)
        : await UdpSocket.bindAny(fallbackPorts);
    final client = Client._internal(
      socket,
      config,
      deviceId: deviceId ?? idGenerator(),
      deviceName: deviceName,
      broadcastTargetPorts: broadcastTargetPorts,
    );
    socket.listen(client._router.route);
    client._startWatchdog();
    return client;
  }

  // -- Identity -------------------------------------------------------------

  /// Rename and/or regenerate this device's broadcast identity.
  ///
  /// Blank names are ignored. While broadcasting, the new identity is
  /// announced immediately so discovery lists update without waiting for the
  /// next tick.
  void updateIdentity({String? deviceName, bool regenerateId = false}) {
    var changed = false;
    if (deviceName != null) {
      final clean = deviceName.trim();
      if (clean.isNotEmpty && clean != _deviceName) {
        _deviceName = clean;
        changed = true;
      }
    }
    if (regenerateId) {
      _deviceId = idGenerator();
      changed = true;
    }
    if (!changed) return;

    if (isBroadcasting) _announce();
    notifyListeners();
    if (regenerateId) onIdRegenerated?.call(_deviceId);
  }

  void _regenerateDeviceId() {
    _deviceId = idGenerator();
    if (isBroadcasting) _announce();
    notifyListeners();
    onIdRegenerated?.call(_deviceId);
  }

  // -- Presence -------------------------------------------------------------

  /// Broadcast identity once so mobiles can discover us across all target ports.
  bool broadcastPresence({int? targetPort, Iterable<int>? targetPorts}) =>
      _announce(targetPort: targetPort, targetPorts: targetPorts);

  bool _announce({int? targetPort, Iterable<int>? targetPorts}) {
    final ports = targetPorts ??
        (targetPort != null ? [targetPort] : _broadcastTargetPorts);
    var allSent = true;
    for (final port in ports) {
      final sent = _socket.broadcast(
        BroadcastPacket(_deviceId, _deviceName),
        targetPort: port,
      );
      if (!sent) allSent = false;
    }
    return allSent;
  }

  /// Broadcast identity every [ClientConfig.broadcastInterval] until
  /// [stopBroadcasting]. Broadcasts to [targetPorts] (or [targetPort]).
  void startBroadcasting({int? targetPort, Iterable<int>? targetPorts}) {
    if (targetPorts != null) {
      _broadcastTargetPorts = targetPorts;
    } else if (targetPort != null) {
      _broadcastTargetPorts = [targetPort];
    }
    _broadcastTimer?.cancel();
    _announce();
    _broadcastTimer = Timer.periodic(
      config.broadcastInterval,
      (_) => _announce(),
    );
    notifyListeners();
  }

  void stopBroadcasting() {
    if (_broadcastTimer == null) return;
    _broadcastTimer?.cancel();
    _broadcastTimer = null;
    notifyListeners();
  }

  // -- Handshake ------------------------------------------------------------

  /// Submit a manually typed 6-digit code (legacy fallback).
  ///
  /// Sends `SHA256(code || requestId)` — proof of knowledge, never the code
  /// itself. The mobile checks it and answers with a [ConnectFinalPacket];
  /// the outcome arrives via [onConnected] / [onCodeRejected].
  ///
  /// Prefer [acceptCompare] for requests that carry a compare code. May be
  /// called again for the same request (typo retry) until the mobile's attempt
  /// budget is spent. Returns `false` when there is nothing pending, the code
  /// is malformed, or the packet failed to hand off to the OS.
  bool verifyCode(String code) {
    final pending = _pendingRequest;
    if (pending == null) return false;
    if (!isValidPairingCodeFormat(code)) return false;

    final sent = _socket.send(
      ConnectAcknowledgePacket.verify(
        requestId: pending.requestId,
        codeHash: pairingCodeHash(code, pending.requestId),
      ),
      targetAddress: pending.address,
      targetPort: pending.port,
    );
    if (!sent) return false;

    _pendingRequest = pending.copyWith(verifySent: true);
    notifyListeners();
    return true;
  }

  /// One-tap numeric comparison: accept the decoded [PendingConnection.compareCode].
  ///
  /// Sends the same `SHA256(code || requestId)` proof as [verifyCode], but the
  /// code comes from the request packet instead of typing. The caller (UI)
  /// must only call this after the human confirmed both screens show the same
  /// code. Returns `false` when there is nothing pending or the request
  /// carries no compare code (legacy sender — use [verifyCode]).
  bool acceptCompare() {
    final pending = _pendingRequest;
    final code = pending?.compareCode;
    if (pending == null || code == null) return false;
    return verifyCode(code);
  }

  /// Reject [_pendingRequest] without (further) typing. Returns `false` when
  /// idle. When a code was already submitted, a disconnect for the proposed
  /// session token is sent along so a mobile side that accepted in the
  /// meantime tears down instead of lingering half-connected.
  bool denyPendingConnection() {
    final pending = _pendingRequest;
    if (pending == null) return false;

    _socket.send(
      ConnectAcknowledgePacket.deny(pending.requestId),
      targetAddress: pending.address,
      targetPort: pending.port,
    );
    if (pending.verifySent) {
      _socket.send(
        DisconnectPacket(pending.sessionToken),
        targetAddress: pending.address,
        targetPort: pending.port,
      );
    }
    _clearPending();
    notifyListeners();
    return true;
  }

  void _clearPending() {
    _pendingTimer?.cancel();
    _pendingTimer = null;
    _pendingRequest = null;
  }

  void _restartPendingTimer() {
    _pendingTimer?.cancel();
    _pendingTimer = Timer(config.pendingTimeout, () {
      final pending = _pendingRequest;
      if (pending == null) return;
      _socket.send(
        ConnectAcknowledgePacket.deny(pending.requestId),
        targetAddress: pending.address,
        targetPort: pending.port,
      );
      _clearPending();
      notifyListeners();
      onPendingExpired?.call();
    });
  }

  /// Tell the peer we're leaving and drop local state.
  /// Returns `false` when not connected.
  bool disconnect() {
    final peer = _connectedPeer;
    if (peer == null) return false;

    _socket.send(
      DisconnectPacket(peer.sessionToken),
      targetAddress: peer.address,
      targetPort: peer.port,
    );
    _endSession(SessionEndReason.local);
    return true;
  }

  void _establishSession(
    PendingConnection pending,
    InternetAddress? address,
    int? port,
  ) {
    final peer = ConnectedPeer(
      deviceId: pending.mobileDeviceId,
      deviceName: pending.mobileDeviceName,
      address: pending.address,
      port: pending.port,
      sessionToken: pending.sessionToken,
    );
    if (address != null && port != null) {
      peer.updateEndpoint(address, port);
    }
    _clearPending();
    _connectedPeer = peer;
    _liveness.reset();
    _liveness.markAlive(DateTime.now());
    _latency.clear();
    notifyListeners();
    onConnected?.call(peer);
  }

  void _endSession(SessionEndReason reason) {
    if (_connectedPeer == null) return;

    _connectedPeer = null;
    _liveness.reset();
    _latency.clear();
    notifyListeners();
    onDisconnected?.call(reason);
  }

  // -- Liveness watchdog ----------------------------------------------------

  void _startWatchdog() {
    _watchdogTimer?.cancel();
    _watchdogTimer = Timer.periodic(config.watchdogInterval, (_) {
      if (_disposed) return;
      if (_connectedPeer == null) return;
      if (_liveness.isExpired(DateTime.now(), config.heartbeatTimeout)) {
        _endSession(SessionEndReason.timeout);
      }
    });
  }

  // -- Packet handlers ------------------------------------------------------

  void _handleConnectRequest(
    ConnectRequestPacket packet,
    InternetAddress address,
    int port,
  ) {
    // `targetId == 0` is a wildcard for manual-IP connects (e.g. over
    // Tailscale, where broadcasts don't arrive): any desktop answers.
    if (packet.targetId != 0 && packet.targetId != _deviceId) return;
    if (_connectedPeer != null) return; // busy: stay connected, ignore.

    // Newest request wins; the previous one (if any) is silently dropped.
    _pendingRequest = PendingConnection(
      requestId: packet.requestId,
      sessionToken: packet.sessionToken,
      mobileDeviceId: packet.requesterId,
      mobileDeviceName: packet.requesterName,
      address: address,
      port: port,
      compareCode: packet.compareCode,
    );
    _restartPendingTimer();
    notifyListeners();
    onPendingConnection?.call(_pendingRequest!);
  }

  void _handleConnectFinal(
    ConnectFinalPacket packet,
    InternetAddress address,
    int port,
  ) {
    final pending = _pendingRequest;
    if (pending == null || packet.requestId != pending.requestId) return;

    if (!packet.accepted) {
      _clearPending();
      notifyListeners();
      onCodeRejected?.call();
      return;
    }

    _establishSession(pending, address, port);
  }

  void _handleConfig(ConfigPacket packet, InternetAddress address, int port) {
    final peer = _connectedPeer;
    if (peer == null || packet.sessionToken != peer.sessionToken) return;

    peer.updateEndpoint(address, port);
    peer.rateHz = packet.rateHz;
    _liveness.markAlive(DateTime.now());
    _socket.send(
      ConfigAckPacket(packet.requestId, packet.rateHz, true),
      targetAddress: peer.address,
      targetPort: peer.port,
    );
    notifyListeners();
  }

  void _handleData(DataPacket packet, InternetAddress address, int port) {
    final peer = _connectedPeer;
    if (peer == null || packet.sessionToken != peer.sessionToken) return;

    peer.updateEndpoint(address, port);
    if (!peer.verifySequence(packet.sequence)) return; // stale / replay.

    _liveness.markAlive(DateTime.now());
    onState?.call(packet.stateData);
  }

  void _handleHeartbeat(
    HeartbeatPacket packet,
    InternetAddress address,
    int port,
  ) {
    final peer = _connectedPeer;
    if (peer == null || packet.sessionToken != peer.sessionToken) return;

    peer.updateEndpoint(address, port);
    _liveness.markAlive(DateTime.now());
  }

  void _handlePing(PingPacket packet, InternetAddress address, int port) {
    final peer = _connectedPeer;
    if (peer == null || packet.sessionToken != peer.sessionToken) return;

    final now = DateTime.now();
    peer.updateEndpoint(address, port);
    // A ping proves liveness just like data/heartbeat do.
    _liveness.markAlive(now);

    // One-way feeder→desktop leg: arrival (our clock) minus send (their
    // clock) minus the feeder-estimated clock offset. Stale offsets only
    // drift slowly, so the newest one always applies.
    final oneWay =
        now.microsecondsSinceEpoch - packet.tSendUs - packet.clockOffsetUs;
    final mean = _latency.add(oneWay)!;
    notifyListeners();
    onLatency?.call(mean);

    _socket.send(
      PongPacket(
        peer.sessionToken,
        packet.pingId,
        packet.tSendUs,
        now.microsecondsSinceEpoch,
      ),
      targetAddress: peer.address,
      targetPort: peer.port,
    );
  }

  void _handleIdConflict(IdConflictPacket packet) {
    if (packet.deviceId != _deviceId) return;
    _regenerateDeviceId();
  }

  void _handleDisconnectRequest(DisconnectPacket packet) {
    final pending = _pendingRequest;
    if (pending != null && packet.sessionToken == pending.sessionToken) {
      // Remote side walked away mid-handshake: drop the prompt silently.
      _clearPending();
      notifyListeners();
      return;
    }

    final peer = _connectedPeer;
    if (peer == null || packet.sessionToken != peer.sessionToken) return;
    _endSession(SessionEndReason.remote);
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;

    _broadcastTimer?.cancel();
    _broadcastTimer = null;
    _watchdogTimer?.cancel();
    _watchdogTimer = null;
    _pendingTimer?.cancel();
    _pendingTimer = null;
    _socket.dispose();
    super.dispose();
  }
}

/// Routes inbound datagrams to the client while carrying their endpoint.
final class _PacketRouter implements PacketRouter {
  _PacketRouter(this._client);

  final Client _client;

  InternetAddress? _address;
  int? _port;

  void route(PacketBuffer buffer) {
    _address = buffer.address;
    _port = buffer.port;
    try {
      buffer.packet.routeTo(this);
    } finally {
      _address = null;
      _port = null;
    }
  }

  @override
  void onBroadcast(BroadcastPacket packet) {
    // Desktop does not discover others; ignore our own echo too.
  }

  @override
  void onConnectRequest(ConnectRequestPacket packet) =>
      _client._handleConnectRequest(packet, _address!, _port!);

  @override
  void onConnectAcknowledge(ConnectAcknowledgePacket packet) {
    // Desktop never initiates connections; nothing acknowledges to us.
  }

  @override
  void onConnectFinal(ConnectFinalPacket packet) =>
      _client._handleConnectFinal(packet, _address!, _port!);

  @override
  void onConfig(ConfigPacket packet) =>
      _client._handleConfig(packet, _address!, _port!);

  @override
  void onConfigAck(ConfigAckPacket packet) {
    // Desktop never proposes config; acks are never addressed to us.
  }

  @override
  void onData(DataPacket packet) =>
      _client._handleData(packet, _address!, _port!);

  @override
  void onHeartbeat(HeartbeatPacket packet) =>
      _client._handleHeartbeat(packet, _address!, _port!);

  @override
  void onPing(PingPacket packet) =>
      _client._handlePing(packet, _address!, _port!);

  @override
  void onPong(PongPacket packet) {
    // Desktop never pings; inbound pongs carry no meaning here.
  }

  @override
  void onIdConflict(IdConflictPacket packet) =>
      _client._handleIdConflict(packet);

  @override
  void onDisconnectRequest(DisconnectPacket packet) =>
      _client._handleDisconnectRequest(packet);
}
