// ignore_for_file: prefer_initializing_formals

import 'dart:async';
import 'dart:io';

import 'package:core/controller_state/controller_state.dart';
import 'package:core/controller_state/controller_state_notifier.dart';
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
import 'package:core/utils/latency_window.dart';
import 'package:core/udp/connected_peer.dart';
import 'package:core/udp/udp_socket.dart';
import 'package:core/utils/id_generator.dart';
import 'package:core/utils/pairing.dart';
import 'package:flutter/foundation.dart';

/// A pending inbound connection request.
///
/// Plan C: the request carries [compareCode], the decoded 6-digit code to
/// display for one-tap numeric comparison ("phone shows X — does yours show
/// X?"). `null` means a legacy request with no code material: fall back to
/// manual typing via [verifyCode].
/// Either path proves knowledge by sending `SHA256(code || requestId)`; the
/// mobile checks it and answers with a [ConnectFinalPacket].
typedef PendingConnection = ({
  int requestId,
  int sessionToken,
  int mobileDeviceId,
  String mobileDeviceName,
  InternetAddress address,
  int port,
  String? compareCode,
});

/// Desktop-side network client.
///
/// Owns the [UdpSocket], answers the pairing handshake, and pushes inbound
/// [DataPacket]s into [controllerState] so `main` only deals with UI and
/// connection decisions.
///
/// A [ChangeNotifier]: listens fire on connection-lifecycle changes
/// ([connectedPeer], [pendingRequest], [deviceId], [deviceName],
/// [isBroadcasting]). High-frequency input goes through [controllerState]
/// instead, so UI should `ListenableBuilder` on each separately.
///
/// Typical `main` flow:
/// ```dart
/// final client = await Client.create(deviceName: 'My PC');
/// client.startBroadcasting(); // mobile discovers us
/// // Plan C: show pendingRequest.compareCode, user taps Match:
/// client.acceptCompare();
/// // or reject: client.denyPendingConnection();
/// ```
class Client extends ChangeNotifier implements PacketRouter {
  final UdpSocket _socket;

  /// Receives every accepted [DataPacket]'s [ControllerState].
  /// Either pass your own (e.g. for `Provider`) via [create], or use the
  /// instance this client creates internally.
  final ControllerStateNotifier controllerState;
  final bool _ownsControllerState;

  int _deviceId;
  int get deviceId => _deviceId;
  set deviceId(int value) {
    if (_deviceId == value) return;
    _deviceId = value;
    notifyListeners();
  }

  String _deviceName;
  String get deviceName => _deviceName;
  set deviceName(String value) {
    if (_deviceName == value) return;
    _deviceName = value;
    notifyListeners();
  }

  /// How long without [DataPacket]/[HeartbeatPacket] before the peer is
  /// considered dead and auto-disconnected.
  final Duration heartbeatTimeout;

  /// How long an unanswered pairing request stays pending before it is
  /// auto-denied and [onPendingExpired] fires.
  final Duration pendingTimeout;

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

  /// Whether a code verification was already submitted for [_pendingRequest].
  /// A late deny then also tears down a possibly half-established mobile
  /// side; without a prior verify the deny alone is unambiguous.
  bool _verifySent = false;

  /// Whether a verification was submitted and the mobile's
  /// [ConnectFinalPacket] verdict is still awaited. UI uses this to show a
  /// "connecting" state between Match and session establishment.
  bool get isVerifying => _verifySent && _pendingRequest != null;

  /// Port the socket is bound to.
  int get port => _socket.port;

  /// Whether [startBroadcasting] is currently active.
  bool get isBroadcasting => _broadcastTimer != null;

  DateTime? _lastPacketAt;

  Timer? _broadcastTimer;
  Timer? _watchdogTimer;
  Timer? _pendingTimer;

  // Sender of the packet currently being routed. [PacketRouter] hooks only
  // receive the packet, so the socket listener stashes the endpoint here
  // before calling `routeTo(this)`.
  InternetAddress? _activeAddress;
  int? _activePort;

  // -- UI hooks (assign from main) -----------------------------------------

  /// Fired when a [ConnectRequestPacket] targeted at [deviceId] arrives.
  /// Show the requester's name and [compareCode], then call [acceptCompare]
  /// (or [denyPendingConnection]).
  void Function(PendingConnection request)? onPendingConnection;

  /// Fired when an unanswered request expired past [pendingTimeout].
  void Function()? onPendingExpired;

  /// Fired when the mobile rejected a submitted code. The request is dead;
  /// the mobile must send a fresh request to retry.
  void Function()? onCodeRejected;

  /// Feeder→desktop one-way latency in microseconds, `null` before the
  /// first ping carrying a clock offset. Rolling mean over the newest
  /// probes (see [LatencyWindow]): the feeder's connect-time burst seeds
  /// it, so the first reading is already stable.
  final LatencyWindow _oneWayWindow = LatencyWindow(5);
  int? get lastOneWayUs => _oneWayWindow.mean;

  /// Fired on every ping with the fresh one-way estimate in microseconds.
  void Function(int oneWayUs)? onLatency;

  /// Fired after the mobile's [ConnectFinalPacket] accepted our verification.
  void Function(ConnectedPeer peer)? onConnected;

  /// Fired when the peer disconnects (remote request, deny, or timeout).
  void Function()? onDisconnected;

  /// Fired after [controllerState] was updated from the network.
  /// Use for side effects (e.g. pushing to ViGEm/vJoy).
  void Function(ControllerState state)? onState;

  /// Fired when [deviceId] collided and was regenerated.
  void Function(int newDeviceId)? onIdRegenerated;

  Client._internal(
    this._socket,
    this.controllerState,
    this._ownsControllerState, {
    required int deviceId,
    required String deviceName,
    required this.heartbeatTimeout,
    required this.pendingTimeout,
  }) : _deviceId = deviceId,
       _deviceName = deviceName;

  static Future<Client> create({
    int port = 5000,
    String deviceName = "OOGA BOOGA PC",
    int? deviceId,
    ControllerStateNotifier? controllerState,
    Duration heartbeatTimeout = const Duration(seconds: 5),
    Duration pendingTimeout = const Duration(minutes: 2),
  }) async {
    final socket = await UdpSocket.create(port);
    final client = Client._internal(
      socket,
      controllerState ?? ControllerStateNotifier(),
      controllerState == null,
      deviceId: deviceId ?? idGenerator(),
      deviceName: deviceName,
      heartbeatTimeout: heartbeatTimeout,
      pendingTimeout: pendingTimeout,
    );
    socket.listen(client._handleBuffer);
    client._startWatchdog();
    return client;
  }

  void _handleBuffer(PacketBuffer buffer) {
    _activeAddress = buffer.address;
    _activePort = buffer.port;
    try {
      buffer.packet.routeTo(this);
    } finally {
      _activeAddress = null;
      _activePort = null;
    }
  }

  // -- Identity ---------------------------------------------------------------

  /// Rename and/or regenerate this device's broadcast identity.
  ///
  /// Blank names are ignored. When [regenerateId] is true a fresh [deviceId]
  /// is generated and [onIdRegenerated] fires. When currently [isBroadcasting],
  /// the new identity is broadcast immediately so discovery lists update
  /// without waiting for the next tick ([targetPort] is forwarded to
  /// [broadcastPresence] for directed-broadcast setups).
  void updateIdentity({
    String? deviceName,
    bool regenerateId = false,
    int? targetPort,
  }) {
    if (deviceName != null) {
      final clean = deviceName.trim();
      if (clean.isNotEmpty) this.deviceName = clean;
    }
    if (regenerateId) {
      deviceId = idGenerator();
      onIdRegenerated?.call(deviceId);
    }
    if (isBroadcasting) broadcastPresence(targetPort: targetPort);
  }

  // -- Presence -------------------------------------------------------------

  /// Broadcast identity once so mobiles can discover us.
  bool broadcastPresence({int? targetPort}) {
    return _socket.broadcast(
      BroadcastPacket(deviceId, deviceName),
      targetPort: targetPort,
    );
  }

  /// Broadcast identity every [interval] until [stopBroadcasting].
  void startBroadcasting({
    Duration interval = const Duration(seconds: 2),
    int? targetPort,
  }) {
    _broadcastTimer?.cancel();
    _broadcastTimer = null;
    broadcastPresence(targetPort: targetPort);
    _broadcastTimer = Timer.periodic(
      interval,
      (_) => broadcastPresence(targetPort: targetPort),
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
  /// Prefer [acceptCompare] for Plan-C requests. May be called again for the
  /// same request (typo retry) until the mobile's attempt budget is spent.
  /// Returns `false` when there is nothing pending, the code is malformed,
  /// or the packet failed to hand off to the OS.
  bool verifyCode(String code) {
    final pending = _pendingRequest;
    if (pending == null) return false;
    if (!isValidPairingCodeFormat(code)) return false;

    final ok = _socket.send(
      ConnectAcknowledgePacket.verify(
        requestId: pending.requestId,
        codeHash: pairingCodeHash(code, pending.requestId),
      ),
      targetAddress: pending.address,
      targetPort: pending.port,
    );
    if (ok) _verifySent = true;
    return ok;
  }

  /// One-tap numeric comparison (Plan C): accept the decoded [compareCode].
  ///
  /// Sends the same `SHA256(code || requestId)` proof as [verifyCode], but
  /// the code comes from the request packet instead of typing. The caller
  /// (UI) must only call this after the human confirmed both screens show
  /// the same code. Returns `false` when there is nothing pending or the
  /// request carries no compare code (legacy sender — use [verifyCode]).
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
    if (_verifySent) {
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
    _verifySent = false;
  }

  void _restartPendingTimer() {
    _pendingTimer?.cancel();
    _pendingTimer = Timer(pendingTimeout, () {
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
    _dropPeer(notify: true);
    return true;
  }

  void _dropPeer({required bool notify}) {
    _connectedPeer = null;
    _lastPacketAt = null;
    _oneWayWindow.clear();
    controllerState.replaceState(ControllerState.neutral);
    notifyListeners();
    if (notify) onDisconnected?.call();
  }

  // -- Liveness watchdog ----------------------------------------------------

  void _startWatchdog() {
    _watchdogTimer?.cancel();
    _watchdogTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final peer = _connectedPeer;
      final last = _lastPacketAt;
      if (peer == null || last == null) return;
      if (DateTime.now().difference(last) > heartbeatTimeout) {
        _dropPeer(notify: true);
      }
    });
  }

  // -- PacketRouter ---------------------------------------------------------

  @override
  void onBroadcast(BroadcastPacket packet) {
    // Desktop does not discover others; ignore our own echo too.
  }

  @override
  void onConnectRequest(ConnectRequestPacket packet) {
    // `targetId == 0` is a wildcard for manual-IP connects (e.g. over
    // Tailscale, where broadcasts don't arrive): any desktop answers.
    if (packet.targetId != 0 && packet.targetId != deviceId) return;
    if (_connectedPeer != null) return; // busy: stay connected, ignore.
    final address = _activeAddress;
    final port = _activePort;
    if (address == null || port == null) return;

    // Newest request wins; the previous one (if any) is silently dropped.
    _pendingRequest = (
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

  @override
  void onConnectAcknowledge(ConnectAcknowledgePacket packet) {
    // Desktop never initiates connections; nothing acknowledges to us.
  }

  @override
  void onConfig(ConfigPacket packet) {
    final peer = _connectedPeer;
    if (peer == null) return;
    if (packet.sessionToken != peer.sessionToken) return;

    final address = _activeAddress;
    final port = _activePort;
    if (address != null && port != null) {
      peer.updateEndpoint(address, port);
    }
    peer.rateHz = packet.rateHz;
    _lastPacketAt = DateTime.now();
    _socket.send(
      ConfigAckPacket(packet.requestId, packet.rateHz, true),
      targetAddress: peer.address,
      targetPort: peer.port,
    );
    notifyListeners();
  }

  @override
  void onConfigAck(ConfigAckPacket packet) {
    // Desktop never proposes config; acks are never addressed to us.
  }

  @override
  void onConnectFinal(ConnectFinalPacket packet) {
    final pending = _pendingRequest;
    if (pending == null || packet.requestId != pending.requestId) return;

    if (!packet.accepted) {
      _clearPending();
      notifyListeners();
      onCodeRejected?.call();
      return;
    }

    final peer = ConnectedPeer(
      deviceId: pending.mobileDeviceId,
      deviceName: pending.mobileDeviceName,
      address: pending.address,
      port: pending.port,
      sessionToken: pending.sessionToken,
    );
    final address = _activeAddress;
    final port = _activePort;
    if (address != null && port != null) {
      peer.updateEndpoint(address, port);
    }
    _clearPending();
    _connectedPeer = peer;
    _lastPacketAt = DateTime.now();
    notifyListeners();
    onConnected?.call(peer);
  }

  @override
  void onData(DataPacket packet) {
    final peer = _connectedPeer;
    if (peer == null) return;
    if (packet.sessionToken != peer.sessionToken) return;

    final address = _activeAddress;
    final port = _activePort;
    if (address != null && port != null) {
      peer.updateEndpoint(address, port);
    }
    if (!peer.verifySequence(packet.sequence)) return; // stale / replay.

    _lastPacketAt = DateTime.now();
    controllerState.replaceState(packet.stateData);
    onState?.call(packet.stateData);
  }

  @override
  void onHeartbeat(HeartbeatPacket packet) {
    final peer = _connectedPeer;
    if (peer == null) return;
    if (packet.sessionToken != peer.sessionToken) return;

    final address = _activeAddress;
    final port = _activePort;
    if (address != null && port != null) {
      peer.updateEndpoint(address, port);
    }
    _lastPacketAt = DateTime.now();
  }

  @override
  void onPing(PingPacket packet) {
    final peer = _connectedPeer;
    if (peer == null) return;
    if (packet.sessionToken != peer.sessionToken) return;

    final address = _activeAddress;
    final port = _activePort;
    if (address != null && port != null) {
      peer.updateEndpoint(address, port);
    }
    // A ping proves liveness just like data/heartbeat do.
    _lastPacketAt = DateTime.now();
    // One-way feeder→desktop leg: arrival (our clock) minus send (their
    // clock) minus the feeder-estimated clock offset. Stale offsets only
    // drift slowly, so the newest one always applies.
    final oneWay =
        DateTime.now().microsecondsSinceEpoch -
        packet.tSendUs -
        packet.clockOffsetUs;
    _oneWayWindow.add(oneWay < 0 ? 0 : oneWay);
    notifyListeners();
    onLatency?.call(_oneWayWindow.mean!);
    _socket.send(
      PongPacket(
        peer.sessionToken,
        packet.pingId,
        packet.tSendUs,
        DateTime.now().microsecondsSinceEpoch,
      ),
      targetAddress: peer.address,
      targetPort: peer.port,
    );
  }

  @override
  void onPong(PongPacket packet) {
    // Desktop never pings; inbound pongs carry no meaning here.
  }

  @override
  void onIdConflict(IdConflictPacket packet) {
    if (packet.deviceId != deviceId) return;
    deviceId = idGenerator();
    onIdRegenerated?.call(deviceId);
  }

  @override
  void onDisconnectRequest(DisconnectPacket packet) {
    final pending = _pendingRequest;
    if (pending != null && packet.sessionToken == pending.sessionToken) {
      // Remote side walked away mid-handshake: drop the prompt silently.
      _clearPending();
      notifyListeners();
      return;
    }
    final peer = _connectedPeer;
    if (peer == null) return;
    if (packet.sessionToken != peer.sessionToken) return;
    _dropPeer(notify: true);
  }

  @override
  void dispose() {
    _broadcastTimer?.cancel();
    _broadcastTimer = null;
    _watchdogTimer?.cancel();
    _watchdogTimer = null;
    _pendingTimer?.cancel();
    _pendingTimer = null;
    _socket.dispose();
    if (_ownsControllerState) controllerState.dispose();
    super.dispose();
  }
}
