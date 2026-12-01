import 'dart:async';

import 'package:injectable/injectable.dart';
import 'package:flutter_socket_webrtc/base/model/socket/PendingAckMessage.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketData.dart';
import 'package:flutter_socket_webrtc/base/socket/ack/AckLocalStore.dart';

/// 发送 socket 数据的回调。
///
/// `AckManager` 不直接依赖具体 socket 实现，而是通过这个回调把待发消息交出去。
typedef AckDataSender = void Function(SocketData message);

/// ACK pending 消息的重试与恢复调度器。
///
/// 这个类主要解决“消息发出后，还没收到 ACK 之前怎么办”的问题。
///
/// 这个类只管理“待确认消息”本身，包括：
/// - 首次登记
/// - 本地持久化
/// - 超时失败
/// - 重试补发
/// - 收到 ACK 后完成对应 `Future`
///
/// 它不负责解析 ACK 报文内容，也不直接管理底层连接建立与断开。
/// 更偏向一个纯状态机/调度器：
/// - `ACKSocketImpl` 决定什么时候调用它
/// - `AckLocalStore` 提供存储能力
/// - `AckMessageUtil` 负责 ACK 报文识别与组装
@lazySingleton
class AckManager {
  AckManager({required AckLocalStore localStore}) : _localStore = localStore;

  final AckLocalStore _localStore;
  static const int _maxRetryCount = 3;
  Duration? _resendInterval;
  AckDataSender? _sendMessage;
  bool Function()? _isConnected;
  Timer? _resendTimer;

  /// 配置 ACK 重试驱动。
  ///
  /// `AckManager` 会使用这里注入的发送回调和连接状态判断，在内部完成自动重试。
  void configureRetry({
    required Duration resendInterval,
    required AckDataSender sendMessage,
    required bool Function() isConnected,
  }) {
    _resendInterval = resendInterval;
    _sendMessage = sendMessage;
    _isConnected = isConnected;
  }

  /// 从本地存储恢复上次尚未收到 ACK 的消息。
  Future<void> initialize() async {
    await _localStore.initialize();
  }

  /// 将一条业务消息登记到 pending 集合。
  ///
  /// 这里不会直接发送首包，只负责：
  /// - 建立本地 pending 记录
  /// - 持久化待确认消息
  /// - 注册 ACK 超时控制
  ///
  /// 真正的首包发送由外层协调器负责执行。
  Future<SocketAckPayload> registerPendingMessage(
    SocketData message, {
    required Duration timeout,
  }) async {
    final PendingAckMessage pendingMessage = _buildPendingMessage(message);
    final String localId = message.localId;
    final Completer<SocketAckPayload> completer = _localStore
        .createAckCompleter(localId);

    await _localStore.savePendingMessage(pendingMessage);

    _scheduleTimeout(localId: localId, timeout: timeout, completer: completer);
    return completer.future;
  }

  /// 告知调度器：socket 已连接，可恢复自动重试。
  void handleSocketConnected() {
    _ensureResendTimer();
    unawaited(_retryPendingMessages(force: true));
  }

  /// 用一条 ACK 结果完成对应的 pending 消息。
  void handleReceivedAck(SocketAckPayload ackPayload) {
    final String localId = ackPayload.localId.trim();
    if (localId.isEmpty) {
      return;
    }

    unawaited(_removePendingMessage(localId));
    final Completer<SocketAckPayload>? completer = _localStore.takeAckCompleter(
      localId,
    );
    if (completer == null || completer.isCompleted) {
      return;
    }

    if (ackPayload.isSuccess) {
      completer.complete(ackPayload);
      return;
    }

    completer.completeError(
      SocketAckException(
        ackPayload.errorMsg.isEmpty
            ? '发送失败(code: ${ackPayload.code})'
            : ackPayload.errorMsg,
      ),
    );
  }

  /// 某条 pending 消息在真正发出前就失败了，需要回滚本地状态并结束等待。
  Future<void> failPendingMessage(String localId, String reason) async {
    final String normalizedLocalId = localId.trim();
    if (normalizedLocalId.isEmpty) {
      return;
    }

    await _removePendingMessage(normalizedLocalId);
    final Completer<SocketAckPayload>? completer = _localStore.takeAckCompleter(
      normalizedLocalId,
    );
    if (completer == null || completer.isCompleted) {
      return;
    }
    completer.completeError(SocketAckException(reason));
  }

  /// 告知调度器：socket 已断开，需要停止自动重试。
  void handleSocketDisconnected(String reason) {
    _stopResendTimer();
    failActiveCompleters(reason);
  }

  /// 释放调度器内部资源。
  void dispose(String reason) {
    _stopResendTimer();
    failActiveCompleters(reason);
  }

  void _ensureResendTimer() {
    if (_resendTimer != null || !_canRetryAutomatically) {
      return;
    }
    _resendTimer = Timer.periodic(_resendInterval!, (_) {
      unawaited(_retryPendingMessages());
    });
  }

  void _stopResendTimer() {
    _resendTimer?.cancel();
    _resendTimer = null;
  }

  /// 扫描当前 pending 消息集合，并按条件触发重发。
  ///
  /// `force=true` 时会忽略时间间隔，常用于刚刚重连完成后的首次补发。
  Future<void> _retryPendingMessages({bool force = false}) async {
    if (!_canRetryAutomatically ||
        !_isConnected!() ||
        !_localStore.hasPendingMessages) {
      return;
    }

    final DateTime now = DateTime.now();
    final List<PendingAckMessage> nextPendingMessages = <PendingAckMessage>[];

    for (final PendingAckMessage message in _localStore.pendingMessages) {
      if (_hasExceededRetryLimit(message)) {
        _handleRetryExceeded(message.localId);
        continue;
      }
      if (!_shouldResendMessage(message, now, _resendInterval!, force: force)) {
        nextPendingMessages.add(message);
        continue;
      }
      nextPendingMessages.add(_resendMessage(message, now, _sendMessage!));
    }

    await _localStore.replacePendingMessages(nextPendingMessages);
  }

  /// 让当前活跃中的 ACK 等待方全部失败。
  ///
  /// 注意这里只结束等待中的 `Future`，不会清空 pending 消息本身，
  /// 这样断线重连后仍然可以继续恢复与补发。
  void failActiveCompleters(String reason) {
    final List<String> localIds = _localStore.activeAckIds;
    for (final String localId in localIds) {
      final Completer<SocketAckPayload>? completer = _localStore
          .takeAckCompleter(localId);
      if (completer != null && !completer.isCompleted) {
        completer.completeError(SocketAckException(reason));
      }
    }
  }

  /// 把发送消息转换成可落盘、可重发的 pending 结构。
  PendingAckMessage _buildPendingMessage(SocketData message) {
    final DateTime now = DateTime.now();
    return PendingAckMessage(
      localId: message.localId,
      message: message,
      createdAt: now.toIso8601String(),
      lastSendAt: now.toIso8601String(),
      retryCount: 0,
    );
  }

  /// 为一条 pending 消息注册 ACK 超时控制。
  void _scheduleTimeout({
    required String localId,
    required Duration timeout,
    required Completer<SocketAckPayload> completer,
  }) {
    Timer(timeout, () {
      if (completer.isCompleted) {
        return;
      }
      unawaited(_removePendingMessage(localId));
      completer.completeError(SocketAckException('ACK 超时: $localId'));
    });
  }

  /// 判断该 pending 消息是否已经超过最大重试次数。
  bool _hasExceededRetryLimit(PendingAckMessage message) {
    return message.retryCount >= _maxRetryCount;
  }

  /// 判断当前时间点是否应该重发这条消息。
  bool _shouldResendMessage(
    PendingAckMessage message,
    DateTime now,
    Duration resendInterval, {
    required bool force,
  }) {
    if (force) {
      return true;
    }
    final DateTime? lastSendAt = DateTime.tryParse(message.lastSendAt);
    if (lastSendAt == null) {
      return true;
    }
    return now.difference(lastSendAt) >= resendInterval;
  }

  /// 执行一次真正的重发，并刷新本地重试状态。
  PendingAckMessage _resendMessage(
    PendingAckMessage message,
    DateTime now,
    AckDataSender sendMessage,
  ) {
    sendMessage(message.message);
    return message.copyWith(
      lastSendAt: now.toIso8601String(),
      retryCount: message.retryCount + 1,
    );
  }

  bool get _canRetryAutomatically =>
      _resendInterval != null && _sendMessage != null && _isConnected != null;

  /// 超过最大重试次数后，移除消息并结束对应等待。
  void _handleRetryExceeded(String localId) {
    final Completer<SocketAckPayload>? completer = _localStore.takeAckCompleter(
      localId,
    );
    if (completer == null || completer.isCompleted) {
      return;
    }
    completer.completeError(SocketAckException('ACK 重试失败: $localId'));
  }

  /// 从内存和本地存储中删除一条 pending 消息。
  Future<void> _removePendingMessage(String localId) {
    return _localStore.removePendingMessage(localId);
  }
}
