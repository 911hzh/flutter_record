import 'package:flutter_socket_webrtc/base/model/socket/SocketData.dart';

abstract interface class SocketProtocol {
  bool get isConnected;

  Stream<SocketConnectionEvent> get connectionEvents;

  Stream<SocketData> get messages;

  Future<void> connect(String endpoint);

  Future<SocketAckPayload> send(SocketData message, {Duration? timeout});

  Future<void> disconnect({int? closeCode, String? reason});

  Future<void> dispose();
}

enum SocketConnectionEventType { connected, disconnected, error }

class SocketConnectionEvent {
  final SocketConnectionEventType type;
  final String message;
  final Object? error;

  const SocketConnectionEvent({required this.type, required this.message, this.error});
}
