// dart format width=80
// GENERATED CODE - DO NOT MODIFY BY HAND

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:flutter_socket_webrtc/base/socket/ack/AckLocalStore.dart'
    as _i309;
import 'package:flutter_socket_webrtc/base/socket/ack/AckManager.dart' as _i973;
import 'package:flutter_socket_webrtc/base/socket/ack/AckMessageUtil.dart'
    as _i402;
import 'package:flutter_socket_webrtc/base/socket/ack/ACKSocketImpl.dart'
    as _i566;
import 'package:flutter_socket_webrtc/base/socket/SocketProtocol.dart' as _i544;
import 'package:flutter_socket_webrtc/base/socket/WebSocketImpl.dart' as _i722;
import 'package:flutter_socket_webrtc/base/store/MeStore.dart' as _i685;
import 'package:flutter_socket_webrtc/base/store/SocketConnectStore.dart'
    as _i707;
import 'package:flutter_socket_webrtc/base/store/SubscribeSocket.dart' as _i129;
import 'package:flutter_socket_webrtc/pages/ChatVideoPage/RTCVideoCallSessionStore.dart'
    as _i976;
import 'package:get_it/get_it.dart' as _i174;
import 'package:injectable/injectable.dart' as _i526;

extension GetItInjectableX on _i174.GetIt {
  // initializes the registration of main-scope dependencies inside of GetIt
  _i174.GetIt init({
    String? environment,
    _i526.EnvironmentFilter? environmentFilter,
  }) {
    final gh = _i526.GetItHelper(this, environment, environmentFilter);
    gh.singleton<_i685.MeStore>(() => _i685.MeStore());
    gh.lazySingleton<_i402.AckMessageUtil>(() => const _i402.AckMessageUtil());
    gh.lazySingleton<_i309.AckLocalStore>(() => _i309.AckLocalStore());
    gh.lazySingleton<_i973.AckManager>(
      () => _i973.AckManager(localStore: gh<_i309.AckLocalStore>()),
    );
    gh.lazySingleton<_i544.SocketProtocol>(
      () => _i722.WebSocketImpl(),
      instanceName: 'rawSocket',
    );
    gh.lazySingleton<_i544.SocketProtocol>(
      () => _i566.ACKSocketImpl(
        socketProtocol: gh<_i544.SocketProtocol>(instanceName: 'rawSocket'),
        pendingQueue: gh<_i973.AckManager>(),
        incomingMessageHandler: gh<_i402.AckMessageUtil>(),
      ),
      instanceName: 'ackSocket',
    );
    gh.singleton<_i707.SocketConnectStore>(
      () => _i707.SocketConnectStore(
        socketProtocol: gh<_i544.SocketProtocol>(instanceName: 'ackSocket'),
        meStore: gh<_i685.MeStore>(),
      ),
    );
    gh.singleton<_i129.SubscribeSocket>(
      () => _i129.SubscribeSocket(
        socketConnectStore: gh<_i707.SocketConnectStore>(),
      ),
    );
    gh.singleton<_i976.RTCVideoCallSessionStore>(
      () => _i976.RTCVideoCallSessionStore(
        socketConnectStore: gh<_i707.SocketConnectStore>(),
        subscribeSocket: gh<_i129.SubscribeSocket>(),
        meStore: gh<_i685.MeStore>(),
      ),
    );
    return this;
  }
}
