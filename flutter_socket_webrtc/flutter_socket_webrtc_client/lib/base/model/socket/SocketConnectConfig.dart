import 'package:json_annotation/json_annotation.dart';

part 'SocketConnectConfig.g.dart';

@JsonSerializable()
class SocketConnectConfig {
  const SocketConnectConfig({required this.endpoint});

  final String endpoint;

  factory SocketConnectConfig.fromJson(Map<String, dynamic> json) =>
      _$SocketConnectConfigFromJson(json);

  Map<String, dynamic> toJson() => _$SocketConnectConfigToJson(this);
}
