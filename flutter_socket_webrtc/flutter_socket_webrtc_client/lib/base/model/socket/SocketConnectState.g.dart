// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'SocketConnectState.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SocketConnectState _$SocketConnectStateFromJson(Map<String, dynamic> json) =>
    SocketConnectState(
      currentEndpoint: json['currentEndpoint'] as String,
      isConnecting: json['isConnecting'] as bool,
      isConnected: json['isConnected'] as bool,
      authPhase: $enumDecode(_$SocketAuthPhaseEnumMap, json['authPhase']),
      logs: (json['logs'] as List<dynamic>).map((e) => e as String).toList(),
      currentToken: json['currentToken'] as String?,
      currentTopic: json['currentTopic'] as String?,
      lastAuthMessage: json['lastAuthMessage'] as String?,
    );

Map<String, dynamic> _$SocketConnectStateToJson(SocketConnectState instance) =>
    <String, dynamic>{
      'currentEndpoint': instance.currentEndpoint,
      'isConnecting': instance.isConnecting,
      'isConnected': instance.isConnected,
      'authPhase': _$SocketAuthPhaseEnumMap[instance.authPhase]!,
      'logs': instance.logs,
      'currentToken': instance.currentToken,
      'currentTopic': instance.currentTopic,
      'lastAuthMessage': instance.lastAuthMessage,
    };

const _$SocketAuthPhaseEnumMap = {
  SocketAuthPhase.disconnected: 'disconnected',
  SocketAuthPhase.connecting: 'connecting',
  SocketAuthPhase.connected: 'connected',
  SocketAuthPhase.authenticating: 'authenticating',
  SocketAuthPhase.authenticated: 'authenticated',
  SocketAuthPhase.authFailed: 'authFailed',
};
