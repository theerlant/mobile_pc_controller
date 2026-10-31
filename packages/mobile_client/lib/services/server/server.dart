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
import 'package:flutter/foundation.dart';
import 'package:mobile_client/services/server/discovered_peer.dart';
import 'package:mobile_client/services/server/pairing_outcome.dart';
import 'package:mobile_client/services/server/pairing_session.dart';
import 'package:mobile_client/services/server/peer_directory.dart';
import 'package:mobile_client/services/server/server_config.dart';
import 'package:mobile_client/services/server/session_liveness.dart';

export 'discovered_peer.dart';
export 'pairing_outcome.dart';
export 'pairing_session.dart' show PairingSession, PairingTarget;
export 'server_config.dart';

/// Result of a manual, address-first connection attempt.
enum ManualConnectResult { started, busy, invalidHost, sendFailed }

/// Why an established session ended.
enum SessionEndReason { local, remote, timeout }

/// Mobile-side network server for discovery, pairing and input streaming.
///
/// The server owns the UDP socket and the session lifecycle. Controller state
/// is streamed by `ControllerService`, which calls [sendState]; the server
/// itself only knows how to put packets on the wire.
class Server extends ChangeNotifier {
  Server._internal(
    this._socket,
    this.config, {
    required this.deviceId,
    required this.deviceName,
  }) : rateHz = config.rateHz;

  final UdpSocket _socket;

  /// Tuning this server was built with.
  final ServerConfig config;

  late final _PacketRouter _router = _PacketRouter(this);

  final PeerDirectory _peers = PeerDirectory();
  final SessionLiveness _liveness = SessionLiveness();

  int deviceId;
  String deviceName;

  /// Confirmed feed rate in Hz. Changed only by [setRateHz] after an ack.
  int rateHz;

  /// Requested feed rate while a [ConfigPacket] is unacked.
  ({int requestId, int rateHz})? _pendingConfig;

  bool get hasPendingConfig => _pendingConfig != null;

  ConnectedPeer? _connectedPeer;
  ConnectedPeer? get connectedPeer => _connectedPeer;
  bool get isConnected => _connectedPeer != null;

  PairingSession? _pendingRequest;
  ConnectedPeer? get pendingPeer => _pendingRequest?.peer;
  String? get pendingPairingCode => _pendingRequest?.code;
  PairingTarget? get pendingTarget => _pendingRequest?.target;
  DateTime? _pendingExpiresAt;
  DateTime? get pendingExpiresAt => _pendingExpiresAt;
  bool get hasPendingConnection => _pendingRequest != null;

  PairingOutcome _lastOutcome = PairingOutcome.none;
  PairingOutcome get lastOutcome => _lastOutcome;

  SessionEndReason? _lastDisconnectReason;
  SessionEndReason? get lastDisconnectReason => _lastDisconnectReason;

  /// Snapshot of known desktops, most recently seen first.
  List<DiscoveredPeer> get discoveredPeers => _peers.snapshot;

  DiscoveredPeer? peerById(int deviceId) => _peers[deviceId];

  void clearDiscovered() => _peers.clear();

  /// Port the socket is bound to.
  int get port => _socket.port;

  Duration get ackTimeout => config.ackTimeout;
  Duration get discoveryTimeout => config.discoveryTimeout;
  Duration get configRetryInterval => config.configRetryInterval;
  int get configMaxAttempts => config.configMaxAttempts;
  int get maxVerifyAttempts => config.maxVerifyAttempts;

  int _sequence = 0;
  int _configRequestId = 0;
  int _lastSendUs = 0;
  int _nextPingId = 0;
  bool _disposed = false;

  Timer? _ackTimer;
  Timer? _sweepTimer;
  Timer? _heartbeatTimer;
  Timer? _configTimer;

  void Function(DiscoveredPeer peer)? onDiscovered;
  void Function(int deviceId)? onLost;
  void Function(ConnectedPeer peer)? onConnected;
  void Function()? onConnectionDenied;
  void Function()? onVerificationFailed;
  void Function()? onConnectTimeout;
  void Function(SessionEndReason reason)? onDisconnected;
  void Function(int newDeviceId)? onIdRegenerated;
  void Function(int rateHz)? onRateChanged;
  void Function()? onConfigTimeout;

  static Future<Server> create({
    int? port,
    Iterable<int> fallbackPorts = defaultMobilePorts,
    String deviceName = 'OOGA BOOGA PHONE',
    int? deviceId,
    ServerConfig config = const ServerConfig(),
  }) async {
    config.validate();

    final socket = port != null
        ? await UdpSocket.create(port)
        : await UdpSocket.bindAny(fallbackPorts);
    final server = Server._internal(
      socket,
      config,
      deviceId: deviceId ?? idGenerator(),
      deviceName: deviceName,
    );
    socket.listen(server._router.route);
    server._startSweepLoop();
    return server;
  }

  // -- Discovery ------------------------------------------------------------

  void _startSweepLoop() {
    _sweepTimer?.cancel();
    _sweepTimer = Timer.periodic(config.discoverySweepInterval, (_) {
      final lost = _peers.removeStale(
        DateTime.now(),
        config.discoveryTimeout,
        keepDeviceId: _connectedPeer?.deviceId,
      );
      if (lost.isEmpty) return;

      for (final id in lost) {
        onLost?.call(id);
      }
      notifyListeners();
    });
  }

  // -- Identity -------------------------------------------------------------

  /// Rename and/or regenerate this device's identity.
  void updateIdentity({String? deviceName, bool regenerateId = false}) {
    var changed = false;
    if (deviceName != null) {
      final clean = deviceName.trim();
      if (clean.isNotEmpty && clean != this.deviceName) {
        this.deviceName = clean;
        changed = true;
      }
    }
    if (regenerateId) {
      deviceId = idGenerator();
      onIdRegenerated?.call(deviceId);
      changed = true;
    }
    if (changed) notifyListeners();
  }

  void _regenerateDeviceId() {
    deviceId = idGenerator();
    notifyListeners();
    onIdRegenerated?.call(deviceId);
  }

  // -- Handshake ------------------------------------------------------------

  /// Request pairing with a known endpoint.
  ///
  /// [targetDeviceId] is the desktop's id from its broadcast, or `0` for a
  /// manual address-first connection.
  bool connect({
    required InternetAddress address,
    required int port,
    required int targetDeviceId,
    String targetDeviceName = 'Desktop',
  }) {
    if (_connectedPeer != null || _pendingRequest != null) return false;

    _lastOutcome = PairingOutcome.none;

    final peer = ConnectedPeer(
      deviceId: targetDeviceId,
      deviceName: targetDeviceName,
      address: address,
      port: port,
      sessionToken: generateToken32(),
    );
    final requestId = generateToken32();
    final code = generatePairingCode();

    final sent = _socket.send(
      ConnectRequestPacket(
        targetDeviceId,
        requestId,
        deviceId,
        deviceName,
        peer.sessionToken,
        encCode: ConnectRequestPacket.obscureCode(
          code,
          requestId,
          peer.sessionToken,
        ),
      ),
      targetAddress: address,
      targetPort: port,
    );
    if (!sent) return false;

    _pendingRequest = PairingSession(
      peer: peer,
      code: code,
      requestId: requestId,
      maxVerifyAttempts: maxVerifyAttempts,
    );
    _pendingExpiresAt = DateTime.now().add(ackTimeout);
    _ackTimer?.cancel();
    _ackTimer = Timer(ackTimeout, () {
      if (_pendingRequest == null) return;
      _finishPairing(PairingOutcome.timeout);
      onConnectTimeout?.call();
    });
    notifyListeners();
    return true;
  }

  /// Connect to a desktop by address, without waiting for a broadcast.
  Future<ManualConnectResult> connectManual({
    required String host,
    int port = defaultDesktopPort,
    String? deviceName,
  }) async {
    if (_connectedPeer != null || _pendingRequest != null) {
      return ManualConnectResult.busy;
    }

    final cleaned = host.trim();
    if (cleaned.isEmpty) return ManualConnectResult.invalidHost;

    InternetAddress? address = InternetAddress.tryParse(cleaned);
    if (address == null) {
      try {
        final resolved = await InternetAddress.lookup(cleaned);
        if (resolved.isEmpty) return ManualConnectResult.invalidHost;
        address = resolved.firstWhere(
          (candidate) => candidate.type == InternetAddressType.IPv4,
          orElse: () => resolved.first,
        );
      } on SocketException {
        return ManualConnectResult.invalidHost;
      }
    }

    if (_connectedPeer != null || _pendingRequest != null) {
      return ManualConnectResult.busy;
    }

    final discovered = _peers.byEndpoint(address, port);
    final started = connect(
      address: address,
      port: port,
      targetDeviceId: discovered?.deviceId ?? 0,
      targetDeviceName: deviceName ?? discovered?.deviceName ?? cleaned,
    );
    return started
        ? ManualConnectResult.started
        : ManualConnectResult.sendFailed;
  }

  /// Convenience wrapper over [connect] using a [DiscoveredPeer] entry.
  bool connectToDiscovered(int deviceId) {
    final discovered = _peers[deviceId];
    if (discovered == null) return false;
    return connect(
      address: discovered.address,
      port: discovered.port,
      targetDeviceId: discovered.deviceId,
      targetDeviceName: discovered.deviceName,
    );
  }

  /// Drop an outstanding request before it is answered.
  bool cancelPendingConnection() {
    final pending = _pendingRequest;
    if (pending == null) return false;
    _socket.send(
      DisconnectPacket(pending.peer.sessionToken),
      targetAddress: pending.peer.address,
      targetPort: pending.peer.port,
    );
    _finishPairing(PairingOutcome.cancelled);
    return true;
  }

  /// Tell the peer we're leaving and drop local state.
  bool disconnect() {
    final peer = _connectedPeer;
    if (peer != null) {
      _socket.send(
        DisconnectPacket(peer.sessionToken),
        targetAddress: peer.address,
        targetPort: peer.port,
      );
      _endSession(SessionEndReason.local);
      return true;
    }
    if (_pendingRequest != null) {
      cancelPendingConnection();
      return true;
    }
    return false;
  }

  void _finishPairing(PairingOutcome outcome) {
    _ackTimer?.cancel();
    _ackTimer = null;
    _pendingRequest = null;
    _pendingExpiresAt = null;
    _lastOutcome = outcome;
    notifyListeners();
  }

  void _establishSession(PairingSession session) {
    _connectedPeer = session.peer;
    session.peer.rateHz = rateHz;
    _sequence = 0;
    _lastSendUs = 0;
    _lastOutcome = PairingOutcome.connected;
    _liveness.reset();
    _liveness.markAlive(DateTime.now());
    _startHeartbeat();
    notifyListeners();
    onConnected?.call(session.peer);
  }

  void _endSession(SessionEndReason reason) {
    if (_connectedPeer == null) return;

    _connectedPeer = null;
    _sequence = 0;
    _lastSendUs = 0;
    _liveness.reset();
    _clearPendingConfig();
    _stopHeartbeat();
    _lastDisconnectReason = reason;
    notifyListeners();
    onDisconnected?.call(reason);
  }

  // -- Outbound state -------------------------------------------------------

  /// Send [state] as the next [DataPacket].
  ///
  /// Returns `false` when disconnected, throttled to [rateHz], or when the
  /// packet failed to hand off to the OS.
  bool sendState(ControllerState state) {
    final peer = _connectedPeer;
    if (peer == null) return false;

    final nowUs = DateTime.now().microsecondsSinceEpoch;
    if (nowUs - _lastSendUs < 1000000 ~/ rateHz) return false;

    final packet = DataPacket(_sequence++, peer.sessionToken, state);
    final sent = _socket.send(
      packet,
      targetAddress: peer.address,
      targetPort: peer.port,
    );
    if (sent) _lastSendUs = nowUs;
    return sent;
  }

  // -- Heartbeat and liveness ----------------------------------------------

  void _startHeartbeat() {
    _stopHeartbeat();
    _heartbeatTimer = Timer.periodic(
      config.heartbeatInterval,
      (_) => _heartbeatTick(),
    );
  }

  void _stopHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  void _heartbeatTick() {
    if (_disposed) return;
    final peer = _connectedPeer;
    if (peer == null) {
      _stopHeartbeat();
      return;
    }

    final now = DateTime.now();
    if (_liveness.isExpired(now, config.connectionTimeout)) {
      _endSession(SessionEndReason.timeout);
      return;
    }

    final pingId = _nextPingId;
    _nextPingId = (_nextPingId + 1) & 0xFFFFFFFF;
    _socket.send(
      PingPacket(
        peer.sessionToken,
        pingId,
        now.microsecondsSinceEpoch,
        clockOffsetUs: _liveness.clockOffsetUs,
      ),
      targetAddress: peer.address,
      targetPort: peer.port,
    );
  }

  // -- Feed-rate negotiation ------------------------------------------------

  /// Propose [rateHz] to the desktop.
  bool setRateHz(int rateHz) {
    final peer = _connectedPeer;
    if (peer == null || _pendingConfig != null) return false;
    if (!isSupportedFeedRate(rateHz)) return false;

    final requestId = _configRequestId;
    _configRequestId = (_configRequestId + 1) & 0xFFFFFFFF;
    var attempts = 0;

    void transmit() {
      _socket.send(
        ConfigPacket(peer.sessionToken, requestId, rateHz),
        targetAddress: peer.address,
        targetPort: peer.port,
      );
    }

    transmit();
    attempts = 1;
    _pendingConfig = (requestId: requestId, rateHz: rateHz);
    notifyListeners();
    _configTimer?.cancel();
    _configTimer = Timer.periodic(config.configRetryInterval, (timer) {
      if (_pendingConfig?.requestId != requestId) {
        timer.cancel();
        return;
      }
      if (attempts >= config.configMaxAttempts) {
        timer.cancel();
        _configTimer = null;
        _pendingConfig = null;
        notifyListeners();
        onConfigTimeout?.call();
        return;
      }
      transmit();
      attempts++;
    });
    return true;
  }

  void _clearPendingConfig() {
    _configTimer?.cancel();
    _configTimer = null;
    _pendingConfig = null;
  }

  // -- Packet handlers ------------------------------------------------------

  void _handleBroadcast(
    BroadcastPacket packet,
    InternetAddress address,
    int port,
  ) {
    if (packet.deviceId == deviceId) {
      _socket.send(
        IdConflictPacket(packet.deviceId),
        targetAddress: address,
        targetPort: port,
      );
      _regenerateDeviceId();
      return;
    }

    final now = DateTime.now();
    final peer = DiscoveredPeer(
      deviceId: packet.deviceId,
      deviceName: packet.deviceName,
      address: address,
      port: port,
      lastSeen: now,
    );
    final isNew = _peers.upsert(peer);

    final connected = _connectedPeer;
    if (connected != null) {
      final sameDevice = connected.deviceId == packet.deviceId;
      final sameManualEndpoint =
          connected.deviceId == 0 &&
          connected.port == port &&
          connected.address.address == address.address;
      if (sameDevice || sameManualEndpoint) {
        connected.updateEndpoint(address, port);
        _liveness.markAlive(now);
      }
    }

    notifyListeners();
    if (isNew) onDiscovered?.call(peer);
  }

  void _handleConnectAcknowledge(
    ConnectAcknowledgePacket packet,
    InternetAddress address,
    int port,
  ) {
    final session = _pendingRequest;
    if (session == null || packet.requestId != session.requestId) return;

    session.peer.updateEndpoint(address, port);

    if (!packet.status) {
      _finishPairing(PairingOutcome.denied);
      onConnectionDenied?.call();
      return;
    }

    final matched = session.verify(packet.codeHash!);
    if (matched == null) return;

    _ackTimer?.cancel();
    _ackTimer = null;
    _pendingRequest = null;
    _pendingExpiresAt = null;
    _socket.send(
      ConnectFinalPacket(session.requestId, matched),
      targetAddress: session.peer.address,
      targetPort: session.peer.port,
    );

    if (!matched) {
      _lastOutcome = PairingOutcome.verificationFailed;
      notifyListeners();
      onVerificationFailed?.call();
      return;
    }

    _establishSession(session);
  }

  void _handlePing(PingPacket packet, InternetAddress address, int port) {
    final peer = _connectedPeer;
    if (peer == null || packet.sessionToken != peer.sessionToken) return;

    peer.updateEndpoint(address, port);
    _liveness.markAlive(DateTime.now());
    _socket.send(
      PongPacket(
        peer.sessionToken,
        packet.pingId,
        packet.tSendUs,
        DateTime.now().microsecondsSinceEpoch,
      ),
      targetAddress: address,
      targetPort: port,
    );
  }

  void _handlePong(PongPacket packet, InternetAddress address, int port) {
    final peer = _connectedPeer;
    if (peer == null || packet.sessionToken != peer.sessionToken) return;

    peer.updateEndpoint(address, port);
    _liveness.recordPong(
      tSendUs: packet.tSendUs,
      tRecvUs: packet.tRecvUs,
      now: DateTime.now(),
    );
    notifyListeners();
  }

  void _handleIdConflict(IdConflictPacket packet) {
    if (packet.deviceId != deviceId) return;
    _regenerateDeviceId();
  }

  void _handleConfigAck(ConfigAckPacket packet) {
    final pending = _pendingConfig;
    final peer = _connectedPeer;
    if (pending == null || peer == null) return;
    if (packet.requestId != pending.requestId) return;

    _liveness.markAlive(DateTime.now());
    _clearPendingConfig();
    if (packet.accepted) {
      rateHz = packet.rateHz;
      peer.rateHz = rateHz;
    }
    notifyListeners();
    if (packet.accepted) onRateChanged?.call(rateHz);
  }

  void _handleDisconnectRequest(DisconnectPacket packet) {
    final pending = _pendingRequest;
    if (pending != null && packet.sessionToken == pending.peer.sessionToken) {
      _finishPairing(PairingOutcome.cancelled);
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

    _stopHeartbeat();
    _clearPendingConfig();
    _ackTimer?.cancel();
    _ackTimer = null;
    _sweepTimer?.cancel();
    _sweepTimer = null;
    _socket.dispose();
    super.dispose();
  }
}

/// Routes inbound datagrams to the server while carrying their endpoint.
final class _PacketRouter implements PacketRouter {
  _PacketRouter(this._server);

  final Server _server;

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
  void onBroadcast(BroadcastPacket packet) =>
      _server._handleBroadcast(packet, _address!, _port!);

  @override
  void onConnectAcknowledge(ConnectAcknowledgePacket packet) =>
      _server._handleConnectAcknowledge(packet, _address!, _port!);

  @override
  void onPing(PingPacket packet) =>
      _server._handlePing(packet, _address!, _port!);

  @override
  void onPong(PongPacket packet) =>
      _server._handlePong(packet, _address!, _port!);

  @override
  void onIdConflict(IdConflictPacket packet) =>
      _server._handleIdConflict(packet);

  @override
  void onConfigAck(ConfigAckPacket packet) => _server._handleConfigAck(packet);

  @override
  void onDisconnectRequest(DisconnectPacket packet) =>
      _server._handleDisconnectRequest(packet);

  @override
  void onConnectRequest(ConnectRequestPacket packet) {}

  @override
  void onConnectFinal(ConnectFinalPacket packet) {}

  @override
  void onData(DataPacket packet) {}

  @override
  void onHeartbeat(HeartbeatPacket packet) {}

  @override
  void onConfig(ConfigPacket packet) {}
}
