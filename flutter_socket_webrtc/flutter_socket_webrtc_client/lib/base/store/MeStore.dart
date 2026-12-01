import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:flutter_socket_webrtc/base/cutil/StoreBase.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketChatModels.dart';

class MeState {
  const MeState({required this.token});

  factory MeState.initial() => MeState(token: _defaultTokenForPlatform());

  final String token;

  MeState copyWith({String? token}) {
    return MeState(token: token ?? this.token);
  }
}

String _defaultTokenForPlatform() {
  if (kIsWeb) {
    return webAuthToken;
  }
  return defaultTargetPlatform == TargetPlatform.android ? webAuthToken : iosAuthToken;
}

@singleton
class MeStore extends StoreBase<MeState> {
  MeStore() : tokenValueNotifier = ValueNotifier<String>(MeState.initial().token), super(MeState.initial());

  final ValueNotifier<String> tokenValueNotifier;

  @override
  Future<MeState> get() async {
    return state;
  }

  void updateToken(String token) {
    final String nextToken = token.trim();
    if (nextToken.isEmpty || nextToken == state.token) {
      return;
    }

    emit(state.copyWith(token: nextToken));
    tokenValueNotifier.value = nextToken;
  }

  @override
  Future<void> close() async {
    tokenValueNotifier.dispose();
    await super.close();
  }
}
