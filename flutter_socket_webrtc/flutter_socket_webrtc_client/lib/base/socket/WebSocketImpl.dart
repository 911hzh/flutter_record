import 'dart:async';
import 'dart:convert';

import 'package:injectable/injectable.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketData.dart';
import 'package:flutter_socket_webrtc/base/socket/SocketProtocol.dart';
import 'package:web_socket_channel/status.dart' as ws_status;
import 'package:web_socket_channel/web_socket_channel.dart';

@Named('rawSocket')
@LazySingleton(as: SocketProtocol)
class WebSocketImpl implements SocketProtocol {
  final StreamController<SocketConnectionEvent> _connectionEventController =
      StreamController<SocketConnectionEvent>.broadcast();
  final StreamController<SocketData> _messageController = StreamController<SocketData>.broadcast();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  bool _isConnected = false;
  bool _isManualDisconnect = false;

  @override
  bool get isConnected => _isConnected;

  @override
  Stream<SocketConnectionEvent> get connectionEvents => _connectionEventController.stream;

  @override
  Stream<SocketData> get messages => _messageController.stream;

  @override
  Future<void> connect(String endpoint) async {
    if (_isConnected) {
      return;
    }

    final Uri? uri = Uri.tryParse(endpoint);
    if (uri == null || !(uri.scheme == 'ws' || uri.scheme == 'wss')) {
      throw ArgumentError('WebSocket 地址必须使用 ws 或 wss 协议');
    }

    _isManualDisconnect = false;

    final WebSocketChannel channel = WebSocketChannel.connect(uri);
    await channel.ready;

    _channel = channel;
    _isConnected = true;
    _connectionEventController.add(
      SocketConnectionEvent(type: SocketConnectionEventType.connected, message: 'WebSocket 已连接到 $endpoint'),
    );

    _subscription = channel.stream.listen(
      (dynamic data) {
        final String rawText = _normalizeMessage(data);
        final SocketData? socketMessage = SocketData.tryParseText(rawText);
        if (socketMessage == null) {
          _connectionEventController.add(
            SocketConnectionEvent(
              type: SocketConnectionEventType.error,
              message: '收到无法解析的 Socket 消息: $rawText',
              error: const FormatException('invalid socket wire message'),
            ),
          );
          return;
        }
        _messageController.add(socketMessage);
      },
      onError: (Object error) {
        _connectionEventController.add(
          SocketConnectionEvent(type: SocketConnectionEventType.error, message: 'WebSocket 连接异常: $error', error: error),
        );
        _clearConnectionState();
      },
      onDone: () {
        final int? closeCode = channel.closeCode;
        final String? closeReason = channel.closeReason;
        final bool shouldNotify = !_isManualDisconnect;
        _clearConnectionState();

        if (shouldNotify) {
          final String reason = closeReason?.isNotEmpty == true ? closeReason! : '远端关闭连接';
          _connectionEventController.add(
            SocketConnectionEvent(
              type: SocketConnectionEventType.disconnected,
              message: 'WebSocket 已断开(code: ${closeCode ?? '-'}, reason: $reason)',
            ),
          );
        }
      },
      cancelOnError: true,
    );
  }

  @override
  Future<SocketAckPayload> send(SocketData message, {Duration? timeout}) async {
    sendData(message);
    return SocketAckPayload(
      localId: message.localId,
      serverId: '',
      timestamp: DateTime.now().millisecondsSinceEpoch,
      code: 200,
      errorMsg: '',
    );
  }

  void sendData(SocketData message) {
    sendEncoded(message.toText());
  }

  void sendEncoded(String message) {
    final WebSocketChannel? channel = _channel;
    if (channel == null) {
      throw StateError('WebSocket 尚未建立连接');
    }
    channel.sink.add(message);
  }

  @override
  Future<void> disconnect({int? closeCode, String? reason}) async {
    final WebSocketChannel? channel = _channel;
    final StreamSubscription<dynamic>? subscription = _subscription;
    if (channel == null) {
      return;
    }

    _isManualDisconnect = true;
    _clearConnectionState();

    try {
      await channel.sink.close(closeCode ?? ws_status.normalClosure, reason);
    } finally {
      await subscription?.cancel();
    }

    _connectionEventController.add(
      const SocketConnectionEvent(type: SocketConnectionEventType.disconnected, message: 'WebSocket 已主动断开'),
    );
    _isManualDisconnect = false;
  }

  @override
  Future<void> dispose() async {
    await disconnect(closeCode: ws_status.goingAway, reason: 'app disposed');
    await _messageController.close();
    await _connectionEventController.close();
  }

  void _clearConnectionState() {
    _subscription = null;
    _channel = null;
    _isConnected = false;
  }

  String _normalizeMessage(dynamic data) {
    if (data is String) {
      return data;
    }
    if (data is List<int>) {
      return utf8.decode(data, allowMalformed: true);
    }
    return data.toString();
  }
}
