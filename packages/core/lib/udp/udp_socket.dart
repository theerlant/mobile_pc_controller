import 'dart:io';

import 'package:core/network_packet/packet_buffer.dart';
import 'package:core/network_packet/packet_resolver.dart';
import 'package:core/network_packet/src/network_packet_base.dart';

final _broadcastIPv4 = InternetAddress("255.255.255.255");

/// Default port range tried by the desktop client for inbound controller connections.
const defaultDesktopPorts = <int>[51500, 51501, 51502, 51503, 51504];

/// Default port range tried by the mobile client for discovery broadcasts and pairing.
const defaultMobilePorts = <int>[51510, 51511, 51512, 51513, 51514];

const defaultDesktopPort = 51500;
const defaultMobilePort = 51510;

class UdpSocket {
  final RawDatagramSocket _socket;
  int get port => _socket.port;

  bool _writeReady = false;

  /// Whether the socket is ready to write.
  /// Calling [send] or [broadcast] when this is `false` might cause them to fail.
  bool get isWriteReady => _writeReady;

  Function(PacketBuffer buffer)? _receiveCallback;
  Function()? _writeReadyCallback;

  final PacketBufferQueue _receivedBuffers = PacketBufferQueue();

  UdpSocket._(this._socket) {
    _socket.listen((event) {
      if (event == RawSocketEvent.read) {
        // Drain the socket buffer.
        while (true) {
          Datagram? datagram = _socket.receive();

          if (datagram == null) break;

          // Drop datagrams that fail to resolve (bad version, unknown
          // type, malformed payload, or invalid hash).
          final packet = resolveNetworkPacket(datagram.data);
          if (packet == null) continue;

          if (_receiveCallback != null) {
            _receiveCallback!.call((
              packet: packet,
              address: datagram.address,
              port: datagram.port,
            ));
          } else {
            _receivedBuffers.add(
              packet,
              address: datagram.address,
              port: datagram.port,
            );
          }
        }
      } else if (event == RawSocketEvent.write) {
        _writeReady = true;

        _writeReadyCallback?.call();
      }
    });
  }

  /// Create a UDPSocket instance for all local networks and bind it to the selected port.
  static Future<UdpSocket> create([
    int port = defaultDesktopPort,
    bool reuseAddress = false,
  ]) async {
    final socket = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      port,
      reuseAddress: reuseAddress,
    );

    socket.broadcastEnabled = true;

    return UdpSocket._(socket);
  }

  /// Attempts to bind to the first available port in [ports].
  ///
  /// Iterates sequentially; if a port is in use (throws [SocketException]),
  /// it falls back to the next one.
  static Future<UdpSocket> bindAny(
    Iterable<int> ports, {
    bool reuseAddress = false,
  }) async {
    SocketException? lastError;
    for (final port in ports) {
      try {
        final socket = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4,
          port,
          reuseAddress: reuseAddress,
        );
        socket.broadcastEnabled = true;
        return UdpSocket._(socket);
      } on SocketException catch (e) {
        lastError = e;
      }
    }
    throw lastError ?? const SocketException("No ports provided to bindAny");
  }

  void dispose() {
    _socket.close();
  }

  /// Immediately send [packet] data to [targetAddress] on [targetPort].
  /// If [targetPort] is ommited, it will use the binding [port].
  ///
  /// Return `true` if the send request is passed to the operating system, but does not indicate the packet is successfully sent to the target.
  bool send(
    NetworkPacket packet, {
    required InternetAddress targetAddress,
    int? targetPort,
  }) {
    final buffer = packet.toBuffer();

    final success =
        _socket.send(buffer, targetAddress, targetPort ?? _socket.port) ==
        buffer.length;

    // Also assign _writeReady
    if (!success) _writeReady = false;

    return success;
  }

  /// Immediately broadcast [packet] data to all local address on [targetPort].
  /// If [targetPort] is ommited, it will use the binding [port].
  ///
  /// Return `true` if the send request is passed to the operating system, but does not indicate the packet is successfully broadcasted.
  bool broadcast(NetworkPacket packet, {int? targetPort}) {
    return send(packet, targetAddress: _broadcastIPv4, targetPort: targetPort);
  }

  /// Assign a listener to [onReceive] event, and optionally [onWriteReady] event.
  ///
  /// Immediately after assigning a listener it will call [onReceive] callback until the buffer is drained, except
  /// if expicitly disabled by setting [drainBuffer].
  /// In the case that [drainBuffer] is `false`, the buffer will be stuck unmanaged even on new [onReceive] event which only drain the OS socket buffer.
  ///
  /// If [onWriteReady] callback is ommited, [isWriteReady] can still be used to assert the socket is ready to send data.
  void listen(
    Function(PacketBuffer buffer) onReceive, {
    Function()? onWriteReady,
    bool drainBuffer = true,
  }) {
    _receiveCallback = onReceive;
    _writeReadyCallback = onWriteReady;

    if (drainBuffer == false) return;

    _receivedBuffers.drain((buffer) => onReceive(buffer));
  }

  /// Immediately clear received data buffer without handling them.
  void dropReceivedBuffers() {
    _receivedBuffers.drop();
  }

  /// Clear received data buffer by passing them to [onBuffer] callback to be handled.
  void drainReceivedBuffers(
    Function(NetworkPacket packet, InternetAddress address, int port) onBuffer,
  ) {
    _receivedBuffers.drain(
      (data) => onBuffer(data.packet, data.address, data.port),
    );
  }
}
