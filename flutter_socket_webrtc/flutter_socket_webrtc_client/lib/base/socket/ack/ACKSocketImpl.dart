import 'dart:async';

import 'package:injectable/injectable.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketData.dart';
import 'package:flutter_socket_webrtc/base/socket/SocketProtocol.dart';
import 'package:flutter_socket_webrtc/base/socket/ack/AckMessageUtil.dart';
import 'package:flutter_socket_webrtc/base/socket/ack/AckManager.dart';

/// ACK 层的统一对外入口。
///
/// 可以把它理解成“ACK 能力壳”:
/// - 对外仍然暴露 `SocketProtocol`
/// - 对内组合原始 socket、pending 消息管理器、ACK 解析工具
///
/// 这个类本身不直接持有复杂的 ACK 细节，而是负责协调三件事：
/// 1. 连接建立前先完成 pending 消息恢复；
/// 2. 发送消息时决定是否进入 ACK 跟踪流程；
/// 3. 收到入站消息后，分发给 ACK 解析器或自动回执逻辑。
///
/// 如果你想找“ACK 能力最终是怎么接到业务侧上的”，通常先看这个类。
@Named('ackSocket')
@LazySingleton(as: SocketProtocol)
class ACKSocketImpl implements SocketProtocol {
  ACKSocketImpl({
    @Named('rawSocket') required SocketProtocol socketProtocol,
    required AckManager pendingQueue,
    required AckMessageUtil incomingMessageHandler,
  }) : _socketProtocol = socketProtocol,
       _pendingQueue = pendingQueue,
       _incomingMessageHandler = incomingMessageHandler {
    _initializeFuture = _pendingQueue.initialize();
    _pendingQueue.configureRetry(
      resendInterval: _defaultResendInterval,
      sendMessage: _sendWithoutTrackingInBackground,
      isConnected: () => _socketProtocol.isConnected,
    );
    _connectionSubscription = _socketProtocol.connectionEvents.listen(
      _handleSocketConnectionEvent,
    );
    _messageSubscription = _socketProtocol.messages.listen(
      _handleSocketMessage,
    );
  }

  static const Duration _defaultAckTimeout = Duration(seconds: 12);
  static const Duration _defaultResendInterval = Duration(seconds: 5);

  final SocketProtocol _socketProtocol;
  final AckManager _pendingQueue;
  final AckMessageUtil _incomingMessageHandler;
  final StreamController<SocketConnectionEvent> _connectionEventController =
      StreamController<SocketConnectionEvent>.broadcast();
  final StreamController<SocketData> _messageController =
      StreamController<SocketData>.broadcast();

  StreamSubscription<SocketConnectionEvent>? _connectionSubscription;
  StreamSubscription<SocketData>? _messageSubscription;
  late final Future<void> _initializeFuture;

  @override
  bool get isConnected => _socketProtocol.isConnected;

  @override
  Stream<SocketConnectionEvent> get connectionEvents =>
      _connectionEventController.stream;

  @override
  Stream<SocketData> get messages => _messageController.stream;

  @override
  /// 建立 WebSocket 连接，并在连接成功后立即尝试补发本地未确认消息。
  Future<void> connect(String endpoint) async {
    await _initializeFuture;
    await _socketProtocol.connect(endpoint);
  }

  @override
  /// 发送一条统一 wire message。
  ///
  /// 普通业务消息会进入 ACK 跟踪流程，等待服务端 `/ack` 回执；
  /// ACK 消息本身或无效消息则直接透传给底层 WebSocket。
  Future<SocketAckPayload> send(SocketData message, {Duration? timeout}) async {
    await _initializeFuture;
    _validateMessage(message);
    if (!_incomingMessageHandler.shouldTrackACK(message)) {
      return _sendWithoutAckTracking(message, timeout: timeout);
    }
    final Future<SocketAckPayload> ackFuture = _pendingQueue
        .registerPendingMessage(
          message,
          timeout: timeout ?? _defaultAckTimeout,
        );
    try {
      await _socketProtocol.send(message, timeout: timeout);
    } catch (error) {
      await _pendingQueue.failPendingMessage(message.localId, '发送失败: $error');
      rethrow;
    }
    return ackFuture;
  }

  @override
  /// 主动断开连接。
  ///
  /// 这里会先让当前等待中的 `Future` 失败，但不会清空本地 pending 消息，
  /// 以便下次重连后继续重发。
  Future<void> disconnect({int? closeCode, String? reason}) async {
    _pendingQueue.handleSocketDisconnected(reason ?? 'socket disconnected');
    await _socketProtocol.disconnect(closeCode: closeCode, reason: reason);
  }

  @override
  /// 释放 ACK 层和底层 WebSocket 资源。
  Future<void> dispose() async {
    _pendingQueue.dispose('socket disposed');
    await _connectionSubscription?.cancel();
    await _messageSubscription?.cancel();
    _connectionSubscription = null;
    _messageSubscription = null;
    await _socketProtocol.dispose();
    await _messageController.close();
    await _connectionEventController.close();
  }

  /// 统一接收底层连接事件，并分发到不同的连接状态处理分支。
  void _handleSocketConnectionEvent(SocketConnectionEvent event) {
    switch (event.type) {
      case SocketConnectionEventType.connected:
        _handleSocketConnected(event);
        break;
      case SocketConnectionEventType.disconnected:
        _handleSocketDisconnected(event);
        break;
      case SocketConnectionEventType.error:
        _handleSocketError(event);
        break;
    }
  }

  /// 对无需 ACK 跟踪的消息执行直接发送。
  Future<SocketAckPayload> _sendWithoutAckTracking(
    SocketData message, {
    Duration? timeout,
  }) async {
    await _socketProtocol.send(message, timeout: timeout);
    return _successAck(message.localId);
  }

  void _sendWithoutTrackingInBackground(SocketData message) {
    unawaited(_socketProtocol.send(message));
  }

  /// 校验 ACK 层要求的最小消息结构。
  void _validateMessage(SocketData message) {
    if (message.localId.trim().isEmpty) {
      throw const SocketAckException('localId 不能为空');
    }
  }

  /// 连接建立后的收尾逻辑：
  /// 启动重试定时器，并优先补发上次遗留的 pending 消息。
  void _handleSocketConnected(SocketConnectionEvent event) {
    _pendingQueue.handleSocketConnected();
    _connectionEventController.add(event);
  }

  /// 处理底层收到的一条 socket 入站消息。
  ///
  /// 所有接收消息统一使用 `SocketData` 表达，业务真正需要解析的数据位于 `payload`。
  void _handleSocketMessage(SocketData socketMessage) {
    _handleReceivedAckMessage(socketMessage);
    _messageController.add(socketMessage);
  }

  /// 处理连接断开或异常事件。
  ///
  /// 此时停止重试循环，并让当前活跃的 ACK 等待方尽快收到失败结果。
  void _handleSocketDisconnected(SocketConnectionEvent event) {
    _pendingQueue.handleSocketDisconnected(event.message);
    _connectionEventController.add(event);
  }

  /// 处理连接错误事件。
  void _handleSocketError(SocketConnectionEvent event) {
    _pendingQueue.handleSocketDisconnected(event.message);
    _connectionEventController.add(event);
  }

  /// 消费一条已经解析成功的入站消息。
  ///
  /// ACK 消息会用于完成对应的 pending 消息等待；
  /// 业务消息如果带有 `localId`，则自动生成一条接收回执。
  void _handleReceivedAckMessage(SocketData socketMessage) {
    final SocketAckPayload? ackPayload = _incomingMessageHandler
        .tryParseAckPayload(socketMessage);
    if (ackPayload != null) {
      _pendingQueue.handleReceivedAck(ackPayload);
      return;
    }
    final SocketData? receiverAckMessage = _incomingMessageHandler
        .buildReceiverAckMessage(socketMessage);
    if (receiverAckMessage == null) {
      return;
    }
    _sendWithoutTrackingInBackground(receiverAckMessage);
  }

  /// 为“不需要 ACK 跟踪”的发送场景构造一个立即成功的 ACK 结果。
  SocketAckPayload _successAck(String localId) {
    return SocketAckPayload(
      localId: localId,
      serverId: '',
      timestamp: DateTime.now().millisecondsSinceEpoch,
      code: 200,
      errorMsg: '',
    );
  }
}
