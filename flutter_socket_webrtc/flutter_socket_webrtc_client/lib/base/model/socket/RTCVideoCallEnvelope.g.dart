// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'RTCVideoCallEnvelope.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RTCVideoCallEnvelope _$RTCVideoCallEnvelopeFromJson(
  Map<String, dynamic> json,
) => RTCVideoCallEnvelope(
  type: RTCVideoCallEnvelope._messageTypeFromJson(json['type'] as String?),
  sessionId: json['sessionId'] as String?,
  roomId: json['roomId'] as String?,
  from: json['from'] as String?,
  to: json['to'] as String?,
  mediaType: json['mediaType'] as String?,
  state: json['state'] as String?,
  sdp: json['sdp'] as String?,
  candidate: json['candidate'] as String?,
  sdpMid: json['sdpMid'] as String?,
  sdpMLineIndex: (json['sdpMLineIndex'] as num?)?.toInt(),
  messageId: json['messageId'] as String?,
  ackEnabled: json['ackEnabled'] as bool?,
  ackStages:
      (json['ackStages'] as List<dynamic>?)?.map((e) => e as String).toList(),
  ackTimeoutMs: (json['ackTimeoutMs'] as num?)?.toInt(),
  message: json['message'] as String?,
  timestamp: json['timestamp'] as String?,
);

Map<String, dynamic> _$RTCVideoCallEnvelopeToJson(
  RTCVideoCallEnvelope instance,
) => <String, dynamic>{
  'type': RTCVideoCallEnvelope._messageTypeToJson(instance.type),
  'sessionId': instance.sessionId,
  'roomId': instance.roomId,
  'from': instance.from,
  'to': instance.to,
  'mediaType': instance.mediaType,
  'state': instance.state,
  'sdp': instance.sdp,
  'candidate': instance.candidate,
  'sdpMid': instance.sdpMid,
  'sdpMLineIndex': instance.sdpMLineIndex,
  'messageId': instance.messageId,
  'ackEnabled': instance.ackEnabled,
  'ackStages': instance.ackStages,
  'ackTimeoutMs': instance.ackTimeoutMs,
  'message': instance.message,
  'timestamp': instance.timestamp,
};
