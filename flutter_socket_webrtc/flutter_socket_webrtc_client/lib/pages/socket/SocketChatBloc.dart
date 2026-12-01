import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketChatModels.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketConnectState.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketData.dart';
import 'package:flutter_socket_webrtc/base/socket/SocketTopics.dart';
import 'package:flutter_socket_webrtc/base/store/SocketConnectStore.dart';
import 'package:flutter_socket_webrtc/base/store/SubscribeSocket.dart';

class SocketChatPageState {
  const SocketChatPageState({
    required this.isConnecting,
    required this.isConnected,
    required this.isAuthenticated,
    required this.currentTopic,
    required this.currentRoomId,
    required this.currentToken,
    required this.logs,
    required this.messages,
  });

  const SocketChatPageState.initial()
    : isConnecting = false,
      isConnected = false,
      isAuthenticated = false,
      currentTopic = socketChatTopic,
      currentRoomId = defaultChatRoomId,
      currentToken = null,
      logs = const <String>[],
      messages = const <SocketChatItem>[];

  final bool isConnecting;
  final bool isConnected;
  final bool isAuthenticated;
  final String currentTopic;
  final String currentRoomId;
  final String? currentToken;
  final List<String> logs;
  final List<SocketChatItem> messages;

  int get offlineDeliveryCount =>
      messages.where((SocketChatItem item) => item.isOfflineDelivery && !item.isMine).length;

  SocketChatPageState copyWith({
    bool? isConnecting,
    bool? isConnected,
    bool? isAuthenticated,
    String? currentTopic,
    String? currentRoomId,
    String? currentToken,
    bool clearCurrentToken = false,
    List<String>? logs,
    List<SocketChatItem>? messages,
  }) {
    return SocketChatPageState(
      isConnecting: isConnecting ?? this.isConnecting,
      isConnected: isConnected ?? this.isConnected,
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      currentTopic: currentTopic ?? this.currentTopic,
      currentRoomId: currentRoomId ?? this.currentRoomId,
      currentToken: clearCurrentToken ? null : (currentToken ?? this.currentToken),
      logs: logs ?? this.logs,
      messages: messages ?? this.messages,
    );
  }
}

class SocketChatBloc extends Cubit<SocketChatPageState> {
  SocketChatBloc({
    required String roomId,
    required SocketConnectStore socketConnectStore,
    required SubscribeSocket subscribeSocket,
  }) : _socketConnectStore = socketConnectStore,
       _subscribeSocket = subscribeSocket,
       super(
         SocketChatPageState.initial().copyWith(
           currentRoomId: roomId.trim().isEmpty ? defaultChatRoomId : roomId.trim(),
         ),
       ) {
    _connectionSubscription = _socketConnectStore.stream.listen(_handleConnectionSnapshot);
    _eventSubscription = _subscribeSocket.chatMessages.listen(_handleSocketMessage);
    _handleConnectionSnapshot(_socketConnectStore.state);
  }

  final SocketConnectStore _socketConnectStore;
  final SubscribeSocket _subscribeSocket;

  StreamSubscription<SocketConnectState>? _connectionSubscription;
  StreamSubscription<SocketData>? _eventSubscription;
  int _clientMessageSeed = 0;
  int _lastConnectionLogCount = 0;

  Future<void> sendChatMessage(
    String content, {
    Map<String, dynamic>? mockAck,
  }) async {
    if (!state.isAuthenticated) {
      _appendLog('Chat', '请先完成带 token 的 WebSocket 连接');
      return;
    }

    final String text = content.trim();
    if (text.isEmpty) {
      _appendLog('Chat', '消息不能为空');
      return;
    }

    final String sender = state.currentToken ?? '';
    final String receiver = _peerTokenOf(sender);
    final String roomId = state.currentRoomId.trim();
    final String clientMessageId = _nextClientMessageId();
    if (roomId.isEmpty) {
      _appendLog('Chat', '请先进入聊天室');
      return;
    }

    final SocketData wireMessage = SocketData(
      type: SocketChatMessageType.chat.value,
      topic: state.currentTopic,
      localId: clientMessageId,
      payload: <String, dynamic>{
        'token': sender,
        'roomId': roomId,
        'content': text,
        'clientMessageId': clientMessageId,
        if (mockAck != null && mockAck.isNotEmpty) 'mockAck': mockAck,
      },
    );
    final List<SocketChatItem> messages = <SocketChatItem>[
      ...state.messages,
      SocketChatItem(
        sender: sender,
        receiver: receiver,
        content: text,
        createdAt: DateTime.now(),
        isMine: true,
        roomId: roomId,
        clientMessageId: clientMessageId,
        deliveryStatus: SocketChatDeliveryStatus.sending,
        isOfflineDelivery: false,
      ),
    ];

    emit(state.copyWith(messages: _trimMessages(messages)));
    _appendLog('Chat ->', '[room:$roomId] $sender -> $receiver: $text');
    _appendLog('Payload ->', wireMessage.toText());

    try {
      final SocketAckPayload ack = await _socketConnectStore.send(wireMessage);
      if (ack.isSuccess) {
        _updateMessageDeliveryStatus(clientMessageId, SocketChatDeliveryStatus.serverReceived);
        _appendLog('Ack', '${ack.localId} -> 服务端已收');
      } else {
        _updateMessageDeliveryStatus(clientMessageId, SocketChatDeliveryStatus.failed);
        _appendLog('Ack', ack.errorMsg.isEmpty ? '发送失败' : ack.errorMsg);
      }
    } catch (error) {
      _updateMessageDeliveryStatus(clientMessageId, SocketChatDeliveryStatus.failed);
      _appendLog('Ack', '发送失败: $error');
    }
  }

  @override
  Future<void> close() async {
    await _connectionSubscription?.cancel();
    await _eventSubscription?.cancel();
    await super.close();
  }

  void _handleConnectionSnapshot(SocketConnectState snapshot) {
    final List<String> connectionLogs = snapshot.logs;
    List<String>? nextLogs;
    if (connectionLogs.length < _lastConnectionLogCount) {
      _lastConnectionLogCount = 0;
    }
    if (connectionLogs.length > _lastConnectionLogCount) {
      nextLogs = <String>[
        ...state.logs,
        ...connectionLogs.skip(_lastConnectionLogCount),
      ];
      if (nextLogs.length > 120) {
        nextLogs = nextLogs.sublist(nextLogs.length - 120);
      }
      _lastConnectionLogCount = connectionLogs.length;
    }

    emit(
      state.copyWith(
        isConnected: snapshot.isConnected,
        isConnecting: snapshot.isConnecting,
        isAuthenticated: snapshot.isAuthenticated,
        currentToken: snapshot.currentToken,
        logs: nextLogs,
      ),
    );
  }

  void _handleSocketMessage(SocketData socketMessage) {
    try {
      final Map<String, dynamic> normalizedPayload = _normalizeIncomingMessage(socketMessage);
      final SocketChatEnvelope envelope = SocketChatEnvelope.fromJson(normalizedPayload);
      if (!_shouldHandleEnvelope(envelope)) {
        return;
      }
      switch (envelope.type) {
        case SocketChatMessageType.roomEnter:
          _appendLog('Room', envelope.message ?? '收到旧版 room_enter 消息，当前 UI 已忽略');
          break;
        case SocketChatMessageType.roomLeave:
          _appendLog('Room', envelope.message ?? '收到旧版 room_leave 消息，当前 UI 已忽略');
          break;
        case SocketChatMessageType.chat:
          final String sender = envelope.from ?? 'unknown';
          final String receiver = envelope.to ?? (state.currentToken ?? 'unknown');
          final String content = envelope.content ?? '';
          final bool isOfflineDelivery = envelope.offlineDelivery == true;
          final String roomId = envelope.roomId ?? state.currentRoomId;
          final DateTime createdAt =
              DateTime.tryParse(envelope.deliveredAt ?? envelope.timestamp ?? '') ?? DateTime.now();
          final List<SocketChatItem> messages = <SocketChatItem>[
            ...state.messages,
            SocketChatItem(
              sender: sender,
              receiver: receiver,
              content: content,
              createdAt: createdAt,
              isMine: sender == state.currentToken,
              roomId: roomId,
              clientMessageId: envelope.clientMessageId,
              isOfflineDelivery: isOfflineDelivery,
            ),
          ];
          emit(state.copyWith(messages: _trimMessages(messages)));
          _appendLog(isOfflineDelivery ? 'Chat <- [离线]' : 'Chat <-', '[room:$roomId] $sender -> $receiver: $content');
          break;
        case SocketChatMessageType.system:
          final String? systemMessage = _normalizeSystemMessage(envelope.message);
          if (systemMessage == null) {
            break;
          }
          final bool isOfflineDelivery = systemMessage.contains('离线消息') || systemMessage.contains('已补发');
          final List<SocketChatItem> messages = <SocketChatItem>[
            ...state.messages,
            SocketChatItem(
              sender: 'system',
              receiver: state.currentToken ?? 'unknown',
              content: systemMessage,
              createdAt: DateTime.tryParse(envelope.timestamp ?? '') ?? DateTime.now(),
              isMine: false,
              roomId: envelope.roomId ?? state.currentRoomId,
              isOfflineDelivery: isOfflineDelivery,
              isSystem: true,
            ),
          ];
          emit(state.copyWith(messages: _trimMessages(messages)));
          _appendLog(isOfflineDelivery ? 'System [离线补发]' : 'System', systemMessage);
          break;
        case SocketChatMessageType.error:
          _appendLog('Error', envelope.message ?? '发生未知错误');
          break;
      }
    } catch (error) {
      _appendLog('Chat Parse Error', '$error');
      _appendLog('Raw', socketMessage.toText());
    }
  }

  void _appendLog(String tag, String message) {
    final DateTime now = DateTime.now();
    final String time = '${_twoDigits(now.hour)}:${_twoDigits(now.minute)}:${_twoDigits(now.second)}';
    final List<String> logs = <String>[...state.logs, '[$time] $tag $message'];
    if (logs.length > 120) {
      logs.removeAt(0);
    }
    emit(state.copyWith(logs: logs));
  }

  void clearLogs() {
    _lastConnectionLogCount = _socketConnectStore.state.logs.length;
    emit(state.copyWith(logs: const <String>[]));
  }

  List<SocketChatItem> _trimMessages(List<SocketChatItem> messages) {
    if (messages.length <= 200) {
      return messages;
    }
    return messages.sublist(messages.length - 200);
  }

  String _peerTokenOf(String token) {
    if (token == iosAuthToken) {
      return webAuthToken;
    }
    if (token == webAuthToken) {
      return iosAuthToken;
    }
    return 'unknown';
  }

  String _twoDigits(int value) {
    return value < 10 ? '0$value' : '$value';
  }

  Map<String, dynamic> _normalizeIncomingMessage(SocketData socketMessage) {
    final Map<String, dynamic> normalized = <String, dynamic>{
      'type': socketMessage.type,
      'topic': socketMessage.topic,
      'localId': socketMessage.localId,
      ...socketMessage.payload,
    };
    normalized['messageId'] ??= normalized['clientMessageId'] ?? socketMessage.localId;
    return normalized;
  }

  bool _shouldHandleEnvelope(SocketChatEnvelope envelope) {
    final String currentRoomId = state.currentRoomId.trim();
    final String envelopeRoomId = envelope.roomId?.trim() ?? '';

    if (envelopeRoomId.isEmpty) {
      return envelope.type == SocketChatMessageType.system || envelope.type == SocketChatMessageType.error;
    }

    return envelopeRoomId == currentRoomId;
  }

  void _updateMessageDeliveryStatus(String clientMessageId, SocketChatDeliveryStatus status) {
    emit(state.copyWith(messages: _updateMessageStatus(clientMessageId, status)));
  }

  String? _normalizeSystemMessage(String? message) {
    final String text = message?.trim() ?? '';
    if (text.isEmpty) {
      return null;
    }
    if (text.contains('请先发送 auth 消息完成登录认证')) {
      return 'WebSocket 已连接，当前连接已通过 token 鉴权';
    }
    if (text.contains('已进入聊天室') || text.contains('已离开聊天室')) {
      return null;
    }
    return text;
  }

  List<SocketChatItem> _updateMessageStatus(String clientMessageId, SocketChatDeliveryStatus status) {
    return state.messages
        .map((SocketChatItem item) {
          if (item.clientMessageId != clientMessageId) {
            return item;
          }

          final SocketChatDeliveryStatus? currentStatus = item.deliveryStatus;
          if (currentStatus != null && _statusPriority(currentStatus) > _statusPriority(status)) {
            return item;
          }

          return item.copyWith(deliveryStatus: status);
        })
        .toList(growable: false);
  }

  int _statusPriority(SocketChatDeliveryStatus status) {
    switch (status) {
      case SocketChatDeliveryStatus.sending:
        return 0;
      case SocketChatDeliveryStatus.serverReceived:
        return 1;
      case SocketChatDeliveryStatus.receiverReceived:
        return 2;
      case SocketChatDeliveryStatus.failed:
        return 3;
    }
  }

  String _nextClientMessageId() {
    _clientMessageSeed += 1;
    return '${DateTime.now().microsecondsSinceEpoch}_$_clientMessageSeed';
  }
}
