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
import 'package:core/network_packet/utils/fixed_time_list_equals.dart';
import 'package:core/udp/connected_peer.dart';
import 'package:core/udp/udp_socket.dart';
import 'package:core/utils/id_generator.dart';
import 'package:core/utils/pairing.dart';
import 'package:flutter/foundation.dart';

/// A desktop discovered passively via [BroadcastPacket].
typedef DiscoveredPeer = ({
  int deviceId,
  String deviceName,
  InternetAddress address,
  int port,
  DateTime lastSeen,
});

/// How a pairing attempt ended.
///
/// Set on the server when a request stops being in flight, so the UI can
/// tell "the desktop declined" from "the codes did not match" from "we ran
/// out of time" without having to correlate the individual callbacks.
enum PairingOutcome {
  /// No attempt has ended yet (a request is in flight, or none was made).
  none,

  /// The desktop accepted the compare code; the session is established.
  connected,

  /// The desktop rejected the request.
  denied,

  /// The desktop submitted a code that did not verify.
  verificationFailed,

  /// No answer arrived before [Server.ackTimeout].
  timeout,

  /// The request was dropped before it was answered: the local side
  /// cancelled it, or the remote walked away.
  cancelled,
}

/// Mobile-side network server (the initiator/sender side).
///
/// Mirrors desktop `Client`: owns the [UdpSocket], discovers desktops from
/// their broadcasts, runs the pairing handshake as the requester, and pushes
/// local [controllerState] out as [DataPacket]s plus idle [HeartbeatPacket]s.
///
/// Pairing (Plan C): [connectToDiscovered] generates a 6-digit code — show
/// [pendingPairingCode] on screen so the desktop user can compare it with
/// the code decoded on the PC. The desktop answers with
/// `SHA256(code || requestId)` and this side verifies it before the session
/// is established.
///
/// A [ChangeNotifier]: listens fire on discovery and connection-lifecycle
/// changes ([discoveredPeers], [pendingPairingCode], [connectedPeer]).
///
/// Typical `main` flow:
/// ```dart
/// final server = await Server.create(deviceName: 'My Phone');
/// server.onDiscovered = (peer) => showInList(peer);
/// server.connectToDiscovered(desktop.deviceId);
/// showPairingCode(server.pendingPairingCode!); // user compares it on the PC
/// server.onConnected = (peer) => goToPadScreen();
/// // pad writes into server.controllerState; auto-send streams it.
/// server.startAutoSend();
/// // on exit: server.disconnect();
/// ```
class Server extends ChangeNotifier implements PacketRouter {
  final UdpSocket _socket;

  /// Source of truth for outbound state. Either pass your own (e.g. shared
  /// with pad widgets) via [create], or use the instance created internally.
  /// Attach streaming with [startAutoSend] or push manually via [sendState].
  final ControllerStateNotifier controllerState;
  final bool _ownsControllerState;

  int deviceId;
  String deviceName;

  /// How long to wait for the whole pairing round-trip (request -> typed
  /// code -> final verdict) before the pending request is dropped and
  /// [onConnectTimeout] fires. Covers human code-entry time, so this is
  /// deliberately generous.
  final Duration ackTimeout;

  /// Maximum code verifications accepted per request. A wrong code consumes
  /// one attempt; the request dies with [onVerificationFailed] when the
  /// budget is spent. Bounds blind online guessing to a negligible slice of
  /// the 10^6 code space per request.
  final int maxVerifyAttempts;

  /// How long since the last broadcast before a discovered peer is pruned
  /// and [onLost] fires.
  final Duration discoveryTimeout;

  /// Cadence of idle [HeartbeatPacket]s while connected (see [startAutoSend]
  /// / [startHeartbeat]).
  Duration heartbeatInterval;

  /// Cadence of [PingPacket]s while probing (see [startPing]).
  Duration pingInterval;

  /// Confirmed feed rate in Hz. Changed only by [setRateHz] once the
  /// desktop acks; throttles [sendState] to this cadence.
  int rateHz;

  /// Outstanding rate proposal awaiting [ConfigAckPacket], `null` when idle.
  ({int requestId, int rateHz})? _pendingConfig;

  /// Whether a rate change is awaiting acknowledgement.
  bool get hasPendingConfig => _pendingConfig != null;

  /// How often an unacked [ConfigPacket] is retransmitted.
  final Duration configRetryInterval;

  /// How many transmits (initial + retries) before a proposal is dropped
  /// and [onConfigTimeout] fires, keeping the previous rate.
  final int configMaxAttempts;

  /// Fired when [rateHz] changes after an ack.
  void Function(int rateHz)? onRateChanged;

  /// Fired when a proposal went unacked past [configMaxAttempts].
  void Function()? onConfigTimeout;

  /// Last measured round-trip in microseconds, `null` before the first
  /// pong. Rolling mean over the newest probes (see [LatencyWindow]);
  /// a connect-time burst seeds it so the first reading is already stable.
  final LatencyWindow _rttWindow = LatencyWindow(5);
  int? get lastRttUs => _rttWindow.mean;

  /// Latest clock-offset estimate (`desktopClock - mobileClock`) in
  /// microseconds, from the newest matched pong (NTP-style: the pong carries
  /// the desktop's receive timestamp, completing the four-timestamp set).
  /// Shared back in each [PingPacket] so the desktop can display the same
  /// feed-direction one-way latency. `0` before the first pong.
  int _lastOffsetUs = 0;

  /// Feed-direction one-way estimate in microseconds: `RTT ~/ 2`.
  ///
  /// True one-way needs synced clocks, which the devices don't have; with
  /// only the feeder's clock, half the round-trip under a symmetric-path
  /// assumption is the honest estimate — and the feeder→desktop direction
  /// is what matters for input lag.
  int? get lastOneWayUs {
    final mean = _rttWindow.mean;
    return mean == null ? null : mean ~/ 2;
  }

  /// Fired on every matched pong with the fresh round-trip in microseconds.
  void Function(int rttUs)? onLatency;

  ConnectedPeer? _connectedPeer;

  /// Currently established peer, `null` when not connected.
  ConnectedPeer? get connectedPeer => _connectedPeer;

  bool get isConnected => _connectedPeer != null;

  /// Outstanding outbound pairing request: the peer-to-be (carrying the
  /// proposed `sessionToken`), the 6-digit code shown on our screen, its
  /// single-use `requestId`, and consumed verify attempts.
  ({ConnectedPeer peer, String code, int requestId, int attempts})?
  _pendingRequest;

  /// Outstanding outbound request awaiting pairing completion, `null` when
  /// idle. See also [pendingPairingCode].
  ConnectedPeer? get pendingPeer => _pendingRequest?.peer;

  /// 6-digit code the desktop shows for comparison, `null` when no request
  /// is outstanding. Display this prominently while [hasPendingConnection]:
  /// the user compares it with the code on the PC screen.
  String? get pendingPairingCode => _pendingRequest?.code;

  bool get hasPendingConnection => _pendingRequest != null;

  PairingOutcome _lastOutcome = PairingOutcome.none;

  /// How the last pairing attempt ended.
  ///
  /// [PairingOutcome.none] while a request is still in flight (and before
  /// the first attempt). The UI reads this to tell "the desktop declined"
  /// from "the codes did not match" from "we ran out of time".
  PairingOutcome get lastOutcome => _lastOutcome;

  final Map<int, DiscoveredPeer> _discovered = {};

  /// Snapshot of currently known desktops, newest-seen last.
  List<DiscoveredPeer> get discoveredPeers => List.of(_discovered.values);

  /// Port the socket is bound to.
  int get port => _socket.port;

  int _sequence = 0;
  int _pingId = 0;
  int _configRequestId = 0;
  int _lastSendUs = 0;
  Timer? _ackTimer;
  Timer? _pruneTimer;
  Timer? _heartbeatTimer;
  Timer? _pingTimer;
  Timer? _configTimer;
  bool _autoSend = false;

  // Sender of the packet currently being routed. [PacketRouter] hooks only
  // receive the packet, so the socket listener stashes the endpoint here
  // before calling `routeTo(this)`.
  InternetAddress? _activeAddress;
  int? _activePort;

  // -- UI hooks (assign from main) -----------------------------------------

  /// Fired when a previously unknown desktop broadcasts.
  void Function(DiscoveredPeer peer)? onDiscovered;

  /// Fired when a discovered peer went quiet past [discoveryTimeout].
  void Function(int deviceId)? onLost;

  /// Fired after the desktop acknowledged our request with `true`.
  void Function(ConnectedPeer peer)? onConnected;

  /// Fired when the desktop acknowledged our request with `false`.
  void Function()? onConnectionDenied;

  /// Fired when a submitted code did not verify (wrong code or attempt
  /// budget spent). The request is dead; [connect] again for a fresh code.
  void Function()? onVerificationFailed;

  /// Fired when no acknowledge arrived within [ackTimeout].
  void Function()? onConnectTimeout;

  /// Fired when the peer disconnects (remote request or local [disconnect]).
  void Function()? onDisconnected;

  /// Fired when [deviceId] collided and was regenerated.
  void Function(int newDeviceId)? onIdRegenerated;

  Server._internal(
    this._socket,
    this.controllerState,
    this._ownsControllerState, {
    required this.deviceId,
    required this.deviceName,
    required this.ackTimeout,
    required this.discoveryTimeout,
    required this.heartbeatInterval,
    required this.pingInterval,
    required this.rateHz,
    required this.configRetryInterval,
    required this.configMaxAttempts,
    required this.maxVerifyAttempts,
  });

  static Future<Server> create({
    // Discovery depends on a well-known port: the desktop broadcasts its
    // presence to port 5000, so the mobile must listen there too.
    // Pass port 0 (ephemeral) for loopback tests only.
    int port = 5000,
    String deviceName = "OOGA BOOGA PHONE",
    int? deviceId,
    ControllerStateNotifier? controllerState,
    Duration ackTimeout = const Duration(seconds: 60),
    Duration discoveryTimeout = const Duration(seconds: 6),
    Duration heartbeatInterval = const Duration(seconds: 1),
    Duration pingInterval = const Duration(seconds: 1),
    int rateHz = 60,
    Duration configRetryInterval = const Duration(milliseconds: 500),
    int configMaxAttempts = 6,
    int maxVerifyAttempts = 3,
  }) async {
    if (!isSupportedFeedRate(rateHz)) {
      throw ArgumentError.value(rateHz, 'rateHz', 'unsupported feed rate');
    }
    final socket = await UdpSocket.create(port);
    final server = Server._internal(
      socket,
      controllerState ?? ControllerStateNotifier(),
      controllerState == null,
      deviceId: deviceId ?? idGenerator(),
      deviceName: deviceName,
      ackTimeout: ackTimeout,
      discoveryTimeout: discoveryTimeout,
      heartbeatInterval: heartbeatInterval,
      pingInterval: pingInterval,
      rateHz: rateHz,
      configRetryInterval: configRetryInterval,
      configMaxAttempts: configMaxAttempts,
      maxVerifyAttempts: maxVerifyAttempts,
    );
    socket.listen(server._handleBuffer);
    server._startPruneLoop();
    return server;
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

  // -- Discovery ------------------------------------------------------------

  DiscoveredPeer? peerById(int deviceId) => _discovered[deviceId];

  void clearDiscovered() => _discovered.clear();

  void _startPruneLoop() {
    _pruneTimer?.cancel();
    _pruneTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final now = DateTime.now();
      final stale = <int>[];
      for (final entry in _discovered.entries) {
        if (now.difference(entry.value.lastSeen) > discoveryTimeout) {
          stale.add(entry.key);
        }
      }
      for (final id in stale) {
        _discovered.remove(id);
        onLost?.call(id);
      }
      if (stale.isNotEmpty) notifyListeners();
    });
  }

  // -- Identity ---------------------------------------------------------------

  /// Rename and/or regenerate this device's identity.
  ///
  /// Blank names are ignored. When [regenerateId] is true a fresh [deviceId]
  /// is generated and [onIdRegenerated] fires.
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

  // -- Handshake (initiator) --------------------------------------------------

  /// Request a pairing with a known endpoint.
  ///
  /// Generates a fresh 6-digit [pendingPairingCode]: show it on screen so the
  /// desktop user can compare it with the code decoded on the PC. The request
  /// carries the code obfuscated with a per-request pad (Plan C).
  ///
  /// No-op (returns `false`) while already connected or awaiting completion.
  /// Returns `false` as well when the request packet failed to hand off to
  /// the OS. The outcome arrives via [onConnected], [onConnectionDenied],
  /// [onVerificationFailed], or [onConnectTimeout].
  bool connect({
    required InternetAddress address,
    required int port,
    required int targetDeviceId,
    String targetDeviceName = 'Desktop',
  }) {
    if (_connectedPeer != null || _pendingRequest != null) return false;

    // A new attempt invalidates the previous outcome.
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

    final ok = _socket.send(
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
    if (!ok) return false;

    _pendingRequest = (peer: peer, code: code, requestId: requestId, attempts: 0);
    _ackTimer?.cancel();
    _ackTimer = Timer(ackTimeout, () {
      if (_pendingRequest == null) return;
      _pendingRequest = null;
      _lastOutcome = PairingOutcome.timeout;
      notifyListeners();
      onConnectTimeout?.call();
    });
    notifyListeners();
    return true;
  }

  /// Convenience wrapper over [connect] using a [DiscoveredPeer] entry.
  /// Returns `false` when [deviceId] is unknown or a session is active.
  bool connectToDiscovered(int deviceId) {
    final discovered = _discovered[deviceId];
    if (discovered == null) return false;
    return connect(
      address: discovered.address,
      port: discovered.port,
      targetDeviceId: discovered.deviceId,
      targetDeviceName: discovered.deviceName,
    );
  }

  /// Drop an outstanding request before it is answered.
  /// Returns `false` when there is nothing pending. Tells the desktop to
  /// clear its prompt so it does not linger until expiry.
  bool cancelPendingConnection() {
    final pending = _pendingRequest;
    if (pending == null) return false;
    _socket.send(
      DisconnectPacket(pending.peer.sessionToken),
      targetAddress: pending.peer.address,
      targetPort: pending.peer.port,
    );
    _ackTimer?.cancel();
    _ackTimer = null;
    _pendingRequest = null;
    _lastOutcome = PairingOutcome.cancelled;
    notifyListeners();
    return true;
  }

  /// Tell the peer we're leaving and drop local state. Also cancels a
  /// pending request. Returns `false` when idle.
  bool disconnect() {
    final peer = _connectedPeer;
    if (peer != null) {
      _socket.send(
        DisconnectPacket(peer.sessionToken),
        targetAddress: peer.address,
        targetPort: peer.port,
      );
      _dropPeer(notify: true);
      return true;
    }
    if (_pendingRequest != null) {
      cancelPendingConnection();
      return true;
    }
    return false;
  }

  void _dropPeer({required bool notify}) {
    _connectedPeer = null;
    _sequence = 0;
    _rttWindow.clear();
    _lastOffsetUs = 0;
    _clearPendingConfig();
    stopHeartbeat();
    stopPing();
    notifyListeners();
    if (notify) onDisconnected?.call();
  }

  // -- Outbound state ---------------------------------------------------------

  /// Send [state] as the next [DataPacket]. Returns `false` when not
  /// connected, when throttled to [rateHz] (latest state wins: the next
  /// change sends fresher data), or when the packet failed to hand off
  /// to the OS.
  bool sendState(ControllerState state) {
    final peer = _connectedPeer;
    if (peer == null) return false;

    final nowUs = DateTime.now().microsecondsSinceEpoch;
    if (nowUs - _lastSendUs < 1000000 ~/ rateHz) return false;
    _lastSendUs = nowUs;

    final packet = DataPacket(_sequence++, peer.sessionToken, state);
    return _socket.send(
      packet,
      targetAddress: peer.address,
      targetPort: peer.port,
    );
  }

  /// Send whatever [controllerState] currently holds.
  bool sendCurrentState() => sendState(controllerState.state);

  void _onLocalStateChanged() => sendCurrentState();

  /// Stream every [controllerState] change plus idle heartbeats until
  /// [stopAutoSend]. Safe to call when not yet connected: packets simply
  /// start flowing once a peer is established.
  void startAutoSend({Duration? heartbeatInterval}) {
    if (heartbeatInterval != null) {
      this.heartbeatInterval = heartbeatInterval;
    }
    if (!_autoSend) {
      _autoSend = true;
      controllerState.addListener(_onLocalStateChanged);
    }
    startHeartbeat();
    sendCurrentState();
  }

  void stopAutoSend() {
    if (_autoSend) {
      _autoSend = false;
      controllerState.removeListener(_onLocalStateChanged);
    }
    stopHeartbeat();
  }

  /// Send idle [HeartbeatPacket]s every [heartbeatInterval] while connected.
  void startHeartbeat() {
    stopHeartbeat();
    _heartbeatTimer = Timer.periodic(heartbeatInterval, (_) {
      final peer = _connectedPeer;
      if (peer == null) return;
      _socket.send(
        HeartbeatPacket(peer.sessionToken),
        targetAddress: peer.address,
        targetPort: peer.port,
      );
    });
  }

  void stopHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  /// Send [PingPacket]s every [pingInterval] while connected until
  /// [stopPing]. Each pong updates [lastRttUs] and fires [onLatency].
  /// Safe to call when not yet connected: probes start flowing once a peer
  /// is established. Stops with the session in [_dropPeer].
  void startPing({Duration? pingInterval}) {
    if (pingInterval != null) {
      this.pingInterval = pingInterval;
    }
    stopPing();
    _pingTimer = Timer.periodic(this.pingInterval, (_) {
      final peer = _connectedPeer;
      if (peer == null) return;
      _socket.send(
        PingPacket(
          peer.sessionToken,
          _pingId,
          DateTime.now().microsecondsSinceEpoch,
          clockOffsetUs: _lastOffsetUs,
        ),
        targetAddress: peer.address,
        targetPort: peer.port,
      );
      _pingId = (_pingId + 1) & 0xFFFFFFFF;
    });
  }

  void stopPing() {
    _pingTimer?.cancel();
    _pingTimer = null;
  }

  // -- Feed-rate negotiation --------------------------------------------------

  /// Propose [rateHz] to the desktop. Must be one of [supportedFeedRates];
  /// returns `false` when idle-unconnected, when a proposal is already
  /// outstanding, or for an unsupported rate.
  ///
  /// Retransmits until [ConfigAckPacket] confirms (see [onRateChanged]) or
  /// [configMaxAttempts] runs out ([onConfigTimeout], previous rate kept).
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
    _configTimer = Timer.periodic(configRetryInterval, (timer) {
      if (_pendingConfig?.requestId != requestId) {
        timer.cancel();
        return;
      }
      if (attempts >= configMaxAttempts) {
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

  /// Probes fired immediately after connect to seed the average.
  static const _burstCount = 5;

  /// Spacing between burst probes.
  static const _burstSpacing = Duration(milliseconds: 20);

  /// Fire [_burstCount] probes up front so [lastRttUs] is a stable mean
  /// within ~100ms of connecting instead of a single jittery sample.
  /// Fire-and-forget: stops early if the session drops mid-burst.
  Future<void> _burstPing() async {
    for (var i = 0; i < _burstCount; i++) {
      final peer = _connectedPeer;
      if (peer == null) return;
      _socket.send(
        PingPacket(
          peer.sessionToken,
          _pingId,
          DateTime.now().microsecondsSinceEpoch,
          clockOffsetUs: _lastOffsetUs,
        ),
        targetAddress: peer.address,
        targetPort: peer.port,
      );
      _pingId = (_pingId + 1) & 0xFFFFFFFF;
      await Future.delayed(_burstSpacing);
    }
  }

  // -- PacketRouter -----------------------------------------------------------

  @override
  void onBroadcast(BroadcastPacket packet) {
    final address = _activeAddress;
    final port = _activePort;
    if (address == null || port == null) return;
    if (packet.deviceId == deviceId) {
      // Our id collided with another device on the network: ask it to
      // regenerate, then regenerate ourselves as well so the clash ends
      // even if our conflict packet is lost.
      _socket.send(
        IdConflictPacket(packet.deviceId),
        targetAddress: address,
        targetPort: port,
      );
      deviceId = idGenerator();
      onIdRegenerated?.call(deviceId);
      notifyListeners();
      return;
    }

    final isNew = !_discovered.containsKey(packet.deviceId);
    final peer = (
      deviceId: packet.deviceId,
      deviceName: packet.deviceName,
      address: address,
      port: port,
      lastSeen: DateTime.now(),
    );
    _discovered[packet.deviceId] = peer;

    // Refresh the endpoint of an established peer that roamed networks.
    final connected = _connectedPeer;
    if (connected != null && connected.deviceId == packet.deviceId) {
      connected.updateEndpoint(address, port);
    }
    notifyListeners();
    if (isNew) onDiscovered?.call(peer);
  }

  @override
  void onConnectRequest(ConnectRequestPacket packet) {
    // Mobile never accepts inbound connections; nothing to do.
  }

  @override
  void onConnectAcknowledge(ConnectAcknowledgePacket packet) {
    final pending = _pendingRequest;
    if (pending == null) return;
    if (packet.requestId != pending.requestId) return;

    final address = _activeAddress;
    final port = _activePort;
    if (address != null && port != null) {
      pending.peer.updateEndpoint(address, port);
    }

    if (!packet.status) {
      _ackTimer?.cancel();
      _ackTimer = null;
      _pendingRequest = null;
      _lastOutcome = PairingOutcome.denied;
      notifyListeners();
      onConnectionDenied?.call();
      return;
    }

    // Desktop submitted a code: check the proof. Wrong codes consume one
    // attempt each; the verdict is only sent once the code matches or the
    // budget is spent, so typos can be retried without a fresh request.
    final attempts = pending.attempts + 1;
    final matches = fixedTimeListEquals(
      packet.codeHash!,
      pairingCodeHash(pending.code, pending.requestId),
    );
    if (!matches && attempts < maxVerifyAttempts) {
      _pendingRequest = (
        peer: pending.peer,
        code: pending.code,
        requestId: pending.requestId,
        attempts: attempts,
      );
      return;
    }

    _ackTimer?.cancel();
    _ackTimer = null;
    _socket.send(
      ConnectFinalPacket(pending.requestId, matches),
      targetAddress: pending.peer.address,
      targetPort: pending.peer.port,
    );
    _pendingRequest = null;
    if (!matches) {
      _lastOutcome = PairingOutcome.verificationFailed;
      notifyListeners();
      onVerificationFailed?.call();
      return;
    }
    _connectedPeer = pending.peer;
    _lastOutcome = PairingOutcome.connected;
    _sequence = 0;
    if (_autoSend) startHeartbeat();
    startPing();
    _burstPing();
    notifyListeners();
    onConnected?.call(pending.peer);
  }

  @override
  void onConnectFinal(ConnectFinalPacket packet) {
    // Mobile initiates; finals are never addressed to us.
  }

  @override
  void onData(DataPacket packet) {
    // Mobile is the sender; inbound data is not part of the protocol.
  }

  @override
  void onHeartbeat(HeartbeatPacket packet) {
    // Mobile is the sender; inbound heartbeats carry no meaning today.
  }

  @override
  void onPing(PingPacket packet) {
    final peer = _connectedPeer;
    if (peer == null) return;
    if (packet.sessionToken != peer.sessionToken) return;

    // Reply only: measuring is the pinger's job. No endpoint or liveness
    // changes here; the desktop's own probes (if any) track those.
    final address = _activeAddress;
    final port = _activePort;
    _socket.send(
      PongPacket(
        peer.sessionToken,
        packet.pingId,
        packet.tSendUs,
        DateTime.now().microsecondsSinceEpoch,
      ),
      targetAddress: address ?? peer.address,
      targetPort: port ?? peer.port,
    );
  }

  @override
  void onPong(PongPacket packet) {
    final peer = _connectedPeer;
    if (peer == null) return;
    if (packet.sessionToken != peer.sessionToken) return;

    final address = _activeAddress;
    final port = _activePort;
    if (address != null && port != null) {
      peer.updateEndpoint(address, port);
    }
    // The reply echoes our own send timestamp, so RTT needs only our clock.
    // Several probes may be in flight (connect-time burst), so any pong
    // for one of the newest 8 sent ids counts; older strays are ignored.
    final age = (_pingId - packet.pingId) & 0xFFFFFFFF;
    if (age == 0 || age > 8) return;
    final nowUs = DateTime.now().microsecondsSinceEpoch;
    final rtt = nowUs - packet.tSendUs;
    _rttWindow.add(rtt < 0 ? 0 : rtt);
    // NTP-style offset: desktop_recv ≈ mobile_send + oneWay + offset, and
    // the pong trip mirrors it, so offset ≈ tRecv - (tSend + tArrive) / 2.
    // (The desktop's reply is immediate, so its send ≈ its receive.)
    _lastOffsetUs = packet.tRecvUs - ((packet.tSendUs + nowUs) ~/ 2);
    notifyListeners();
    onLatency?.call(_rttWindow.mean!);
  }

  @override
  void onIdConflict(IdConflictPacket packet) {
    if (packet.deviceId != deviceId) return;
    deviceId = idGenerator();
    notifyListeners();
    onIdRegenerated?.call(deviceId);
  }

  @override
  void onConfig(ConfigPacket packet) {
    // Mobile proposes; configs are never addressed to us.
  }

  @override
  void onConfigAck(ConfigAckPacket packet) {
    final pending = _pendingConfig;
    final peer = _connectedPeer;
    if (pending == null || peer == null) return;
    if (packet.requestId != pending.requestId) return;

    _clearPendingConfig();
    if (packet.accepted) {
      rateHz = packet.rateHz;
    }
    notifyListeners();
    if (packet.accepted) onRateChanged?.call(rateHz);
  }

  @override
  void onDisconnectRequest(DisconnectPacket packet) {
    final pending = _pendingRequest;
    if (pending != null &&
        packet.sessionToken == pending.peer.sessionToken) {
      // Remote side walked away mid-handshake (e.g. desktop deny raced our
      // cancel): drop silently. The deny/timeout path owns the hooks.
      _ackTimer?.cancel();
      _ackTimer = null;
      _pendingRequest = null;
      _lastOutcome = PairingOutcome.cancelled;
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
    stopAutoSend();
    stopPing();
    _clearPendingConfig();
    _ackTimer?.cancel();
    _ackTimer = null;
    _pruneTimer?.cancel();
    _pruneTimer = null;
    _socket.dispose();
    if (_ownsControllerState) controllerState.dispose();
    super.dispose();
  }
}
