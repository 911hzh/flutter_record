import 'package:json_annotation/json_annotation.dart';

part 'SocketConnectState.g.dart';

@JsonEnum(alwaysCreate: true)
enum SocketAuthPhase {
  disconnected,
  connecting,
  connected,
  authenticating,
  authenticated,
  authFailed,
}

@JsonSerializable()
class SocketConnectState {
  const SocketConnectState({
    required this.currentEndpoint,
    required this.isConnecting,
    required this.isConnected,
    required this.authPhase,
    required this.logs,
    this.currentToken,
    this.currentTopic,
    this.lastAuthMessage,
  });

  const SocketConnectState.initial()
      : currentEndpoint = '',
        isConnecting = false,
        isConnected = false,
        authPhase = SocketAuthPhase.disconnected,
        logs = const <String>[],
        currentToken = null,
        currentTopic = null,
        lastAuthMessage = null;

  final String currentEndpoint;
  final bool isConnecting;
  final bool isConnected;
  final SocketAuthPhase authPhase;
  final List<String> logs;
  final String? currentToken;
  final String? currentTopic;
  final String? lastAuthMessage;

  bool get isAuthenticated => authPhase == SocketAuthPhase.authenticated;

  SocketConnectState copyWith({
    String? currentEndpoint,
    bool? isConnecting,
    bool? isConnected,
    SocketAuthPhase? authPhase,
    List<String>? logs,
    String? currentToken,
    bool clearCurrentToken = false,
    String? currentTopic,
    bool clearCurrentTopic = false,
    String? lastAuthMessage,
    bool clearLastAuthMessage = false,
  }) {
    return SocketConnectState(
      currentEndpoint: currentEndpoint ?? this.currentEndpoint,
      isConnecting: isConnecting ?? this.isConnecting,
      isConnected: isConnected ?? this.isConnected,
      authPhase: authPhase ?? this.authPhase,
      logs: logs ?? this.logs,
      currentToken:
          clearCurrentToken ? null : (currentToken ?? this.currentToken),
      currentTopic:
          clearCurrentTopic ? null : (currentTopic ?? this.currentTopic),
      lastAuthMessage: clearLastAuthMessage
          ? null
          : (lastAuthMessage ?? this.lastAuthMessage),
    );
  }

  factory SocketConnectState.fromJson(Map<String, dynamic> json) =>
      _$SocketConnectStateFromJson(json);

  Map<String, dynamic> toJson() => _$SocketConnectStateToJson(this);
}
