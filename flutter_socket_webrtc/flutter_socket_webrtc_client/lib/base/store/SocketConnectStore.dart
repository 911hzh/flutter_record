import 'dart:async';
import 'dart:convert';

import 'package:injectable/injectable.dart';
import 'package:flutter_socket_webrtc/base/cutil/StoreBase.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketConnectConfig.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketConnectState.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketData.dart';
import 'package:flutter_socket_webrtc/base/socket/SocketProtocol.dart';
import 'package:flutter_socket_webrtc/base/socket/SocketTopics.dart';
import 'package:flutter_socket_webrtc/base/store/MeStore.dart';

@singleton
class SocketConnectStore extends StoreBase<SocketConnectState> {
  SocketConnectStore({
    @Named('ackSocket') required SocketProtocol socketProtocol,
    required MeStore meStore,
  })
    : _socketProtocol = socketProtocol,
      _meStore = meStore,
      super(SocketConnectState.initial().copyWith(currentToken: meStore.state.token, currentTopic: socketChatTopic)) {
    _connectionEventSubscription = _socketProtocol.connectionEvents.listen(_handleSocketConnectionEvent);
    _messageSubscription = _socketProtocol.messages.listen(_handleSocketMessage);
    _meStore.tokenValueNotifier.addListener(_onMeTokenChanged);
  }

  final SocketProtocol _socketProtocol;
  final MeStore _meStore;
  final StreamController<SocketData> _messageController = StreamController<SocketData>.broadcast();

  StreamSubscription<SocketConnectionEvent>? _connectionEventSubscription;
  StreamSubscription<SocketData>? _messageSubscription;
  Stream<SocketData> get messages => _messageController.stream;

  @override
  Future<SocketConnectState> get() async {
    return state;
  }

  void _onMeTokenChanged() {
    final String nextToken = _meStore.tokenValueNotifier.value.trim();
    if (nextToken.isEmpty || nextToken == state.currentToken) {
      return;
    }

    emit(state.copyWith(currentToken: nextToken));
    unawaited(_reconnectAndAuthenticateForTokenChange(nextToken));
  }

  Future<void> connect(SocketConnectConfig config) async {
    final String endpoint = config.endpoint.trim();
    final String token = _meStore.state.token.trim();
    if (endpoint.isEmpty) {
      _appendLog('WebSocket', 'URL 不能为空');
      return;
    }
    if (token.isEmpty) {
      _appendLog('Auth', '连接前请先配置 token');
      return;
    }

    if (state.isConnecting) {
      return;
    }

    final bool shouldReconnect = state.isConnected && endpoint != state.currentEndpoint;
    if (shouldReconnect) {
      await disconnect(reason: 'switch endpoint');
    } else if (state.isConnected) {
      return;
    }

    emit(
      state.copyWith(
        currentEndpoint: endpoint,
        isConnecting: true,
        isConnected: false,
        authPhase: SocketAuthPhase.connecting,
        clearLastAuthMessage: true,
      ),
    );
    _appendLog('WebSocket', '开始连接 $endpoint');

    try {
      await _socketProtocol.connect(_buildEndpointWithToken(endpoint, token));
      if (_socketProtocol.isConnected) {
        emit(
          state.copyWith(
            isConnecting: false,
            isConnected: true,
            currentToken: token,
            currentTopic: socketChatTopic,
            authPhase: SocketAuthPhase.authenticated,
          ),
        );
        _appendLog('Auth', '连接握手已完成 token 鉴权');
      }
    } catch (error) {
      final String message = '连接失败或 token 无效: $error';
      _appendLog('WebSocket', message);
      emit(
        state.copyWith(
          isConnecting: false,
          isConnected: false,
          authPhase: SocketAuthPhase.authFailed,
          lastAuthMessage: message,
        ),
      );
    }
  }

  Future<SocketAckPayload> send(SocketData message, {Duration? timeout}) async {
    if (!state.isConnected) {
      throw const SocketAckException('请先建立连接');
    }

    try {
      _appendSocketPacketLog('send', message);
      final SocketAckPayload ack = await _socketProtocol.send(message, timeout: timeout);
      return ack;
    } catch (error) {
      _appendLog('WebSocket', '发送失败: $error');
      rethrow;
    }
  }

  Future<SocketAckPayload> dispatch({
    required String topic,
    required String type,
    required String localId,
    Map<String, dynamic> payload = const <String, dynamic>{},
    Duration? timeout,
  }) {
    return send(SocketData(type: type, topic: topic, localId: localId, payload: payload), timeout: timeout);
  }

  Future<SocketAckPayload> sendRaw(String message, {Duration? timeout}) async {
    final String text = message.trim();
    if (text.isEmpty) {
      throw const SocketAckException('消息不能为空');
    }

    final dynamic decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic>) {
      throw const SocketAckException('消息必须是 JSON Object');
    }

    final SocketData wireMessage = SocketData.fromJson(decoded);
    if (wireMessage.type.isEmpty || wireMessage.topic.isEmpty || wireMessage.localId.isEmpty) {
      throw const SocketAckException('raw 消息必须包含 type / topic / localId');
    }

    return send(wireMessage, timeout: timeout);
  }

  Future<void> disconnect({String? reason}) async {
    if (!state.isConnected && !state.isConnecting) {
      return;
    }

    await _socketProtocol.disconnect(reason: reason ?? 'user disconnect');
    emit(state.copyWith(isConnecting: false, isConnected: false, authPhase: SocketAuthPhase.disconnected));
  }

  @override
  Future<void> close() async {
    _meStore.tokenValueNotifier.removeListener(_onMeTokenChanged);
    await _connectionEventSubscription?.cancel();
    await _messageSubscription?.cancel();
    _connectionEventSubscription = null;
    _messageSubscription = null;
    await _socketProtocol.dispose();
    await _messageController.close();
    await super.close();
  }

  Future<void> _reconnectAndAuthenticateForTokenChange(String token) async {
    final String endpoint = state.currentEndpoint.trim();
    if (endpoint.isEmpty) {
      return;
    }

    _appendLog('Auth', '检测到 token 已更新，准备断开并使用新 token 重连');
    await disconnect(reason: 'token changed');
    await connect(SocketConnectConfig(endpoint: endpoint));
    if (state.isConnected && state.currentToken != token) {
      emit(state.copyWith(currentToken: token));
    }
  }

  void _handleSocketConnectionEvent(SocketConnectionEvent event) {
    switch (event.type) {
      case SocketConnectionEventType.connected:
        emit(
          state.copyWith(
            isConnecting: false,
            isConnected: true,
            currentToken: _meStore.state.token,
            currentTopic: socketChatTopic,
            authPhase: SocketAuthPhase.authenticated,
            clearLastAuthMessage: true,
          ),
        );
        _appendLog('WebSocket', event.message);
        break;
      case SocketConnectionEventType.disconnected:
        emit(state.copyWith(isConnecting: false, isConnected: false, authPhase: SocketAuthPhase.disconnected));
        _appendLog('WebSocket', event.message);
        break;
      case SocketConnectionEventType.error:
        emit(
          state.copyWith(
            isConnecting: false,
            isConnected: false,
            authPhase: SocketAuthPhase.authFailed,
            lastAuthMessage: event.message,
          ),
        );
        _appendLog('WebSocket', event.message);
        break;
    }
  }

  void _handleSocketMessage(SocketData socketMessage) {
    _appendSocketPacketLog('receive', socketMessage);
    _messageController.add(socketMessage);
  }

  void _appendSocketPacketLog(String action, SocketData message) {
    _appendLog(
      'socket',
      '$action localId=${message.localId} type=${message.type} topic=${message.topic}',
    );
  }

  void _appendLog(String tag, String message) {
    final DateTime now = DateTime.now();
    final String time = '${_twoDigits(now.hour)}:${_twoDigits(now.minute)}:${_twoDigits(now.second)}';
    final List<String> logs = <String>[...state.logs, '[$time] $tag $message'];
    if (logs.length > 200) {
      logs.removeAt(0);
    }
    emit(state.copyWith(logs: logs));
  }

  void clearLogs() {
    emit(state.copyWith(logs: const <String>[]));
  }

  String _twoDigits(int value) {
    return value < 10 ? '0$value' : '$value';
  }

  String _buildEndpointWithToken(String endpoint, String token) {
    final Uri uri = Uri.parse(endpoint);
    final Map<String, String> queryParameters = Map<String, String>.from(uri.queryParameters);
    queryParameters['token'] = token;
    return uri.replace(queryParameters: queryParameters).toString();
  }
}
