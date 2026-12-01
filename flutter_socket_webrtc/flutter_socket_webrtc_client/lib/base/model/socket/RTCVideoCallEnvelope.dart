import 'package:json_annotation/json_annotation.dart';
import 'package:flutter_socket_webrtc/base/model/socket/RTCVideoCallModels.dart';

part 'RTCVideoCallEnvelope.g.dart';

@JsonSerializable()
class RTCVideoCallEnvelope {
  const RTCVideoCallEnvelope({
    required this.type,
    this.sessionId,
    this.roomId,
    this.from,
    this.to,
    this.mediaType,
    this.state,
    this.sdp,
    this.candidate,
    this.sdpMid,
    this.sdpMLineIndex,
    this.messageId,
    this.ackEnabled,
    this.ackStages,
    this.ackTimeoutMs,
    this.message,
    this.timestamp,
  });

  @JsonKey(fromJson: _messageTypeFromJson, toJson: _messageTypeToJson)
  final RTCVideoCallMessageType type;
  final String? sessionId;
  final String? roomId;
  final String? from;
  final String? to;
  final String? mediaType;
  final String? state;
  final String? sdp;
  final String? candidate;
  final String? sdpMid;
  final int? sdpMLineIndex;
  final String? messageId;
  final bool? ackEnabled;
  final List<String>? ackStages;
  final int? ackTimeoutMs;
  final String? message;
  final String? timestamp;

  factory RTCVideoCallEnvelope.fromJson(Map<String, dynamic> json) =>
      _$RTCVideoCallEnvelopeFromJson(json);

  Map<String, dynamic> toJson() => _$RTCVideoCallEnvelopeToJson(this);

  static RTCVideoCallMessageType _messageTypeFromJson(String? value) {
    final RTCVideoCallMessageType? type = RTCVideoCallMessageTypeX.fromValue(
      value,
    );
    if (type == null) {
      throw FormatException('unsupported video call type: $value');
    }
    return type;
  }

  static String _messageTypeToJson(RTCVideoCallMessageType value) =>
      value.value;
}
