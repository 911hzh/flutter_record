import 'package:json_annotation/json_annotation.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketData.dart';

part 'PendingAckMessage.g.dart';

/// 本地持久化的一条 ACK pending 消息。
///
/// 这份数据会在 App 重启或连接恢复后重新装载，用于继续补发未确认消息。
@JsonSerializable(explicitToJson: true)
class PendingAckMessage {
  const PendingAckMessage({
    required this.localId,
    required this.message,
    required this.createdAt,
    required this.lastSendAt,
    required this.retryCount,
  });

  final String localId;
  final SocketData message;
  final String createdAt;
  final String lastSendAt;
  final int retryCount;

  /// 返回一个更新后的副本，便于在重试时刷新时间与计数。
  PendingAckMessage copyWith({
    SocketData? message,
    String? createdAt,
    String? lastSendAt,
    int? retryCount,
  }) {
    return PendingAckMessage(
      localId: localId,
      message: message ?? this.message,
      createdAt: createdAt ?? this.createdAt,
      lastSendAt: lastSendAt ?? this.lastSendAt,
      retryCount: retryCount ?? this.retryCount,
    );
  }

  /// 序列化为可写入本地存储的 JSON 结构。
  Map<String, dynamic> toJson() => _$PendingAckMessageToJson(this);

  /// 从本地持久化数据恢复为内存对象。
  factory PendingAckMessage.fromJson(Map<String, dynamic> json) =>
      _$PendingAckMessageFromJson(json);
}
