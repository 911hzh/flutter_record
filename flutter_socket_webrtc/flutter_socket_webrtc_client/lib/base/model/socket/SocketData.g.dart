// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'SocketData.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SocketData _$SocketDataFromJson(Map<String, dynamic> json) => SocketData(
  type: SocketData._stringFromJson(json['type']),
  topic: SocketData._stringFromJson(json['topic']),
  localId: SocketData._stringFromJson(json['localId']),
  payload:
      json['payload'] == null
          ? const <String, dynamic>{}
          : SocketData._payloadFromJson(json['payload']),
);

Map<String, dynamic> _$SocketDataToJson(SocketData instance) =>
    <String, dynamic>{
      'type': instance.type,
      'topic': instance.topic,
      'localId': instance.localId,
      'payload': instance.payload,
    };

SocketAckPayload _$SocketAckPayloadFromJson(Map<String, dynamic> json) =>
    SocketAckPayload(
      localId: SocketData._stringFromJson(json['localId']),
      serverId: SocketData._stringFromJson(json['serverId']),
      timestamp: SocketAckPayload._intFromJson(json['timestamp']),
      code: SocketAckPayload._intFromJson(json['code']),
      errorMsg: SocketData._stringFromJson(json['errorMsg']),
    );

Map<String, dynamic> _$SocketAckPayloadToJson(SocketAckPayload instance) =>
    <String, dynamic>{
      'localId': instance.localId,
      'serverId': instance.serverId,
      'timestamp': instance.timestamp,
      'code': instance.code,
      'errorMsg': instance.errorMsg,
    };
