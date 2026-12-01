import 'dart:convert';

import 'package:flutter_socket_webrtc/base/socket/ack/AckStage.dart';
import 'package:flutter_socket_webrtc/base/socket/SocketTopics.dart';

const String defaultChatRoomId = '0001';
const String iosAuthToken = 'iOS_TOKEN';
const String webAuthToken = 'WEB_TOKEN';

const List<String> supportedChatTokens = <String>[iosAuthToken, webAuthToken];

enum SocketChatMessageType { roomEnter, roomLeave, chat, system, error }

enum SocketChatDeliveryStatus { sending, serverReceived, receiverReceived, failed }

extension SocketChatMessageTypeX on SocketChatMessageType {
  String get value {
    switch (this) {
      case SocketChatMessageType.roomEnter:
        return 'room_enter';
      case SocketChatMessageType.roomLeave:
        return 'room_leave';
      case SocketChatMessageType.chat:
        return 'chat';
      case SocketChatMessageType.system:
        return 'system';
      case SocketChatMessageType.error:
        return 'error';
    }
  }

  static SocketChatMessageType? fromValue(String? value) {
    switch (value) {
      case 'room_enter':
        return SocketChatMessageType.roomEnter;
      case 'room_leave':
        return SocketChatMessageType.roomLeave;
      case 'chat':
        return SocketChatMessageType.chat;
      case 'system':
        return SocketChatMessageType.system;
      case 'error':
        return SocketChatMessageType.error;
      default:
        return null;
    }
  }
}

extension SocketChatDeliveryStatusX on SocketChatDeliveryStatus {
  String get value {
    switch (this) {
      case SocketChatDeliveryStatus.sending:
        return 'sending';
      case SocketChatDeliveryStatus.serverReceived:
        return 'server_received';
      case SocketChatDeliveryStatus.receiverReceived:
        return 'receiver_received';
      case SocketChatDeliveryStatus.failed:
        return 'failed';
    }
  }

  String get label {
    switch (this) {
      case SocketChatDeliveryStatus.sending:
        return '发送中';
      case SocketChatDeliveryStatus.serverReceived:
        return '服务端已收';
      case SocketChatDeliveryStatus.receiverReceived:
        return '对方已收';
      case SocketChatDeliveryStatus.failed:
        return '发送失败';
    }
  }

  static SocketChatDeliveryStatus? fromValue(String? value) {
    switch (value) {
      case 'sending':
        return SocketChatDeliveryStatus.sending;
      case 'server_received':
        return SocketChatDeliveryStatus.serverReceived;
      case 'receiver_received':
        return SocketChatDeliveryStatus.receiverReceived;
      case 'failed':
        return SocketChatDeliveryStatus.failed;
      default:
        return null;
    }
  }
}

class SocketChatEnvelope {
  const SocketChatEnvelope({
    required this.type,
    required this.topic,
    this.roomId,
    this.token,
    this.from,
    this.to,
    this.content,
    this.data,
    this.offlineDelivery,
    this.deliveredAt,
    this.clientMessageId,
    this.messageId,
    this.ackEnabled,
    this.ackStages,
    this.status,
    this.message,
    this.timestamp,
  });

  final SocketChatMessageType type;
  final String topic;
  final String? roomId;
  final String? token;
  final String? from;
  final String? to;
  final String? content;
  final Map<String, dynamic>? data;
  final bool? offlineDelivery;
  final String? deliveredAt;
  final String? clientMessageId;
  final String? messageId;
  final bool? ackEnabled;
  final List<String>? ackStages;
  final SocketChatDeliveryStatus? status;
  final String? message;
  final String? timestamp;

  factory SocketChatEnvelope.roomEnter({
    required String token,
    required String roomId,
    String topic = socketChatTopic,
  }) {
    return SocketChatEnvelope(
      type: SocketChatMessageType.roomEnter,
      topic: topic,
      roomId: roomId,
      token: token,
      data: <String, dynamic>{'token': token, 'roomId': roomId},
    );
  }

  factory SocketChatEnvelope.roomLeave({
    required String token,
    required String roomId,
    String topic = socketChatTopic,
  }) {
    return SocketChatEnvelope(
      type: SocketChatMessageType.roomLeave,
      topic: topic,
      roomId: roomId,
      token: token,
      data: <String, dynamic>{'token': token, 'roomId': roomId},
    );
  }

  factory SocketChatEnvelope.chat({
    required String token,
    required String roomId,
    required String content,
    required String clientMessageId,
    String topic = socketChatTopic,
    bool ackEnabled = true,
    List<AckStage> ackStages = const <AckStage>[AckStage.serverReceived, AckStage.receiverReceived],
    Map<String, dynamic> data = const <String, dynamic>{},
  }) {
    return SocketChatEnvelope(
      type: SocketChatMessageType.chat,
      topic: topic,
      roomId: roomId,
      token: token,
      content: content,
      clientMessageId: clientMessageId,
      messageId: clientMessageId,
      ackEnabled: ackEnabled,
      ackStages: ackStages.map((AckStage stage) => stage.value).toList(growable: false),
      data: <String, dynamic>{'content': content, 'clientMessageId': clientMessageId, ...data},
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'type': type.value,
      'topic': topic,
      if (roomId != null) 'roomId': roomId,
      if (token != null) 'token': token,
      if (from != null) 'from': from,
      if (to != null) 'to': to,
      if (content != null) 'content': content,
      if (data != null) 'data': data,
      if (offlineDelivery != null) 'offlineDelivery': offlineDelivery,
      if (deliveredAt != null) 'deliveredAt': deliveredAt,
      if (clientMessageId != null) 'clientMessageId': clientMessageId,
      if (messageId != null) 'messageId': messageId,
      if (ackEnabled != null) 'ackEnabled': ackEnabled,
      if (ackStages != null) 'ackStages': ackStages,
      if (status != null) 'status': status!.value,
      if (message != null) 'message': message,
      if (timestamp != null) 'timestamp': timestamp,
    };
  }

  String toText() => jsonEncode(toJson());

  factory SocketChatEnvelope.fromText(String text) {
    final dynamic decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('socket chat payload is not an object');
    }
    return SocketChatEnvelope.fromJson(decoded);
  }

  factory SocketChatEnvelope.fromJson(Map<String, dynamic> json) {
    final SocketChatMessageType? type = SocketChatMessageTypeX.fromValue(json['type'] as String?);
    if (type == null) {
      throw FormatException('unsupported chat message type: ${json['type']}');
    }

    return SocketChatEnvelope(
      type: type,
      topic: (json['topic'] as String?) ?? socketChatTopic,
      roomId: json['roomId'] as String?,
      token: json['token'] as String?,
      from: json['from'] as String?,
      to: json['to'] as String?,
      content: json['content'] as String? ?? (json['data'] as Map<String, dynamic>?)?['content'] as String?,
      data: json['data'] as Map<String, dynamic>?,
      offlineDelivery: json['offlineDelivery'] as bool?,
      deliveredAt: json['deliveredAt'] as String?,
      clientMessageId:
          json['clientMessageId'] as String? ??
          json['messageId'] as String? ??
          (json['data'] as Map<String, dynamic>?)?['clientMessageId'] as String?,
      messageId: json['messageId'] as String? ?? json['clientMessageId'] as String?,
      ackEnabled: json['ackEnabled'] as bool?,
      ackStages: (json['ackStages'] as List<dynamic>?)?.whereType<String>().toList(growable: false),
      status: SocketChatDeliveryStatusX.fromValue(json['status'] as String?),
      message: json['message'] as String?,
      timestamp: json['timestamp'] as String?,
    );
  }
}

class SocketChatItem {
  const SocketChatItem({
    required this.sender,
    required this.receiver,
    required this.content,
    required this.createdAt,
    required this.isMine,
    required this.roomId,
    this.clientMessageId,
    this.deliveryStatus,
    this.isOfflineDelivery = false,
    this.isSystem = false,
  });

  final String sender;
  final String receiver;
  final String content;
  final DateTime createdAt;
  final bool isMine;
  final String roomId;
  final String? clientMessageId;
  final SocketChatDeliveryStatus? deliveryStatus;
  final bool isOfflineDelivery;
  final bool isSystem;

  SocketChatItem copyWith({
    String? sender,
    String? receiver,
    String? content,
    DateTime? createdAt,
    bool? isMine,
    String? roomId,
    String? clientMessageId,
    SocketChatDeliveryStatus? deliveryStatus,
    bool? isOfflineDelivery,
    bool? isSystem,
  }) {
    return SocketChatItem(
      sender: sender ?? this.sender,
      receiver: receiver ?? this.receiver,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      isMine: isMine ?? this.isMine,
      roomId: roomId ?? this.roomId,
      clientMessageId: clientMessageId ?? this.clientMessageId,
      deliveryStatus: deliveryStatus ?? this.deliveryStatus,
      isOfflineDelivery: isOfflineDelivery ?? this.isOfflineDelivery,
      isSystem: isSystem ?? this.isSystem,
    );
  }
}
