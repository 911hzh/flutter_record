import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:flutter_socket_webrtc/base/model/socket/PendingAckMessage.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketData.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ACK 本地状态仓库。
///
/// 基于 `SharedPreferences` 持久化 pending 消息，同时在内存中维护运行态等待对象。
///
/// 这个类负责 ACK 相关状态的集中持有：
/// - 可持久化的 pending 消息
/// - 当前进程内等待 ACK 的 completer
///
/// 你可以把它理解成 ACK 模块里的“小仓库”：
/// - 持久化相关问题在这里解决
/// - 内存态的 `Completer` 也统一挂在这里
/// - 外层不需要再关心“改了内存后是否要手动写盘”
@lazySingleton
class AckLocalStore {
  static const String _pendingMessagesKey = 'socket_ack_pending_messages_v1';

  final Map<String, PendingAckMessage> _pendingMessages =
      <String, PendingAckMessage>{};
  final Map<String, Completer<SocketAckPayload>> _ackCompleters =
      <String, Completer<SocketAckPayload>>{};

  bool _initialized = false;

  /// 初始化 store，并从本地恢复 pending 消息。
  Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    _initialized = true;
    final Map<String, PendingAckMessage> restored = await _readAll();
    _pendingMessages
      ..clear()
      ..addAll(restored);
  }

  List<PendingAckMessage> get pendingMessages =>
      _pendingMessages.values.toList(growable: false);

  bool get hasPendingMessages => _pendingMessages.isNotEmpty;

  List<String> get activeAckIds => _ackCompleters.keys.toList(growable: false);

  /// 创建并登记一个等待 ACK 的 completer。
  Completer<SocketAckPayload> createAckCompleter(String localId) {
    final Completer<SocketAckPayload> completer = Completer<SocketAckPayload>();
    _ackCompleters[localId] = completer;
    return completer;
  }

  /// 取出并移除某条消息对应的 ACK completer。
  Completer<SocketAckPayload>? takeAckCompleter(String localId) {
    return _ackCompleters.remove(localId);
  }

  /// 保存或覆盖单条 pending 消息，并立即同步到本地磁盘。
  Future<void> savePendingMessage(PendingAckMessage message) async {
    _pendingMessages[message.localId] = message;
    await _writeAll(_pendingMessages);
  }

  /// 读取某条 pending 消息。
  PendingAckMessage? pendingMessageOf(String localId) {
    return _pendingMessages[localId];
  }

  /// 删除一条 pending 消息，并立即同步到本地磁盘。
  Future<void> removePendingMessage(String localId) async {
    _pendingMessages.remove(localId);
    await _writeAll(_pendingMessages);
  }

  /// 用一份新的 pending 快照替换当前内存状态，并立即同步到本地磁盘。
  Future<void> replacePendingMessages(
    Iterable<PendingAckMessage> messages,
  ) async {
    _pendingMessages
      ..clear()
      ..addEntries(
        messages.map(
          (PendingAckMessage message) =>
              MapEntry<String, PendingAckMessage>(message.localId, message),
        ),
      );
    await _writeAll(_pendingMessages);
  }

  /// 获取底层 `SharedPreferences` 实例。
  Future<SharedPreferences> _preferences() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (error, stackTrace) {
      debugPrint('AckLocalStore SharedPreferences.getInstance() 失败: $error');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  /// 读取当前所有本地 pending 消息。
  Future<Map<String, PendingAckMessage>> _readAll() async {
    try {
      final SharedPreferences preferences = await _preferences();
      final String raw = preferences.getString(_pendingMessagesKey) ?? '';
      return _decodeMessages(raw);
    } catch (error, stackTrace) {
      debugPrint('AckLocalStore 读取 pending 消息失败: $error');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  /// 将本地 JSON 文本反序列化为 pending 消息 Map。
  Map<String, PendingAckMessage> _decodeMessages(String raw) {
    if (raw.trim().isEmpty) {
      return <String, PendingAckMessage>{};
    }

    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return <String, PendingAckMessage>{};
      }
      return decoded.map(
        (String key, dynamic value) => MapEntry<String, PendingAckMessage>(
          key,
          PendingAckMessage.fromJson(Map<String, dynamic>.from(value as Map)),
        ),
      );
    } catch (_) {
      return <String, PendingAckMessage>{};
    }
  }

  /// 把当前 pending 消息快照整体写回本地。
  Future<void> _writeAll(Map<String, PendingAckMessage> messages) async {
    try {
      final SharedPreferences preferences = await _preferences();
      final Map<String, dynamic> encoded = messages.map(
        (String key, PendingAckMessage value) =>
            MapEntry<String, dynamic>(key, value.toJson()),
      );
      await preferences.setString(_pendingMessagesKey, jsonEncode(encoded));
    } catch (error, stackTrace) {
      debugPrint('AckLocalStore 写入 pending 消息失败: $error');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }
}
