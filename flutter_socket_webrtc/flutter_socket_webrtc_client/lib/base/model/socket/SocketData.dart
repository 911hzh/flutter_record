import 'dart:convert';

import 'package:json_annotation/json_annotation.dart';

part 'SocketData.g.dart';

@JsonSerializable()
class SocketData {
  const SocketData({
    required this.type,
    required this.topic,
    required this.localId,
    this.payload = const <String, dynamic>{},
  });

  @JsonKey(fromJson: _stringFromJson)
  final String type;

  @JsonKey(fromJson: _stringFromJson)
  final String topic;

  @JsonKey(fromJson: _stringFromJson)
  final String localId;

  @JsonKey(fromJson: _payloadFromJson)
  final Map<String, dynamic> payload;

  factory SocketData.fromJson(Map<String, dynamic> json) =>
      _$SocketDataFromJson(json);

  factory SocketData.fromText(String text) {
    final dynamic decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('socket payload is not an object');
    }
    return SocketData.fromJson(decoded);
  }

  static SocketData? tryParseText(String text) {
    try {
      return SocketData.fromText(text);
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> toJson() => _$SocketDataToJson(this);

  String toText() => jsonEncode(toJson());

  static String _stringFromJson(Object? value) =>
      value?.toString().trim() ?? '';

  static Map<String, dynamic> _payloadFromJson(Object? value) =>
      Map<String, dynamic>.from((value as Map?) ?? const <String, dynamic>{});
}

@JsonSerializable()
class SocketAckPayload {
  const SocketAckPayload({
    required this.localId,
    required this.serverId,
    required this.timestamp,
    required this.code,
    required this.errorMsg,
  });

  @JsonKey(fromJson: SocketData._stringFromJson)
  final String localId;

  @JsonKey(fromJson: SocketData._stringFromJson)
  final String serverId;

  @JsonKey(fromJson: _intFromJson)
  final int timestamp;

  @JsonKey(fromJson: _intFromJson)
  final int code;

  @JsonKey(fromJson: SocketData._stringFromJson)
  final String errorMsg;

  bool get isSuccess => code == 200;

  factory SocketAckPayload.fromJson(Map<String, dynamic> json) =>
      _$SocketAckPayloadFromJson(json);

  Map<String, dynamic> toJson() => _$SocketAckPayloadToJson(this);

  static int _intFromJson(Object? value) => (value as num?)?.toInt() ?? 0;
}

class SocketAckException implements Exception {
  const SocketAckException(this.message);

  final String message;

  @override
  String toString() => message;
}
