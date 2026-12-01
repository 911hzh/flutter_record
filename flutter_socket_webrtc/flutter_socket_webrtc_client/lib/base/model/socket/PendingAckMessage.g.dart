// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'PendingAckMessage.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PendingAckMessage _$PendingAckMessageFromJson(Map<String, dynamic> json) =>
    PendingAckMessage(
      localId: json['localId'] as String,
      message: SocketData.fromJson(json['message'] as Map<String, dynamic>),
      createdAt: json['createdAt'] as String,
      lastSendAt: json['lastSendAt'] as String,
      retryCount: (json['retryCount'] as num).toInt(),
    );

Map<String, dynamic> _$PendingAckMessageToJson(PendingAckMessage instance) =>
    <String, dynamic>{
      'localId': instance.localId,
      'message': instance.message.toJson(),
      'createdAt': instance.createdAt,
      'lastSendAt': instance.lastSendAt,
      'retryCount': instance.retryCount,
    };
