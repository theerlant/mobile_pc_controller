import 'package:core/network_packet/packets/broadcast_packet.dart';
import 'package:core/network_packet/packets/config_packets.dart';
import 'package:core/network_packet/packets/connect_establish_packets.dart';
import 'package:core/network_packet/packets/data_packet.dart';
import 'package:core/network_packet/packets/disconnect_packet.dart';
import 'package:core/network_packet/packets/heartbeat_packet.dart';
import 'package:core/network_packet/packets/id_conflict_packet.dart';
import 'package:core/network_packet/packets/ping_packets.dart';

/// Interface containing hooks for each packet type.
///
/// After [PacketResolver] resolves the raw bytes to a packet,
/// you can call [Packet.routeTo()]
abstract interface class PacketRouter {
  void onBroadcast(BroadcastPacket packet);
  void onConnectRequest(ConnectRequestPacket packet);
  void onConnectAcknowledge(ConnectAcknowledgePacket packet);
  void onConnectFinal(ConnectFinalPacket packet);
  void onData(DataPacket packet);
  void onHeartbeat(HeartbeatPacket packet);
  void onPing(PingPacket packet);
  void onPong(PongPacket packet);
  void onConfig(ConfigPacket packet);
  void onConfigAck(ConfigAckPacket packet);
  void onIdConflict(IdConflictPacket packet);
  void onDisconnectRequest(DisconnectPacket packet);
}
