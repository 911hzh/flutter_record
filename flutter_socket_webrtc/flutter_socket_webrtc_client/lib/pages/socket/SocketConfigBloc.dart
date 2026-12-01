import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketConnectConfig.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketConnectState.dart';
import 'package:flutter_socket_webrtc/base/store/MeStore.dart';
import 'package:flutter_socket_webrtc/base/store/SocketConnectStore.dart';

class SocketConfigState {
  const SocketConfigState({required this.connection});

  final SocketConnectState connection;

  SocketConfigState copyWith({SocketConnectState? connection}) {
    return SocketConfigState(connection: connection ?? this.connection);
  }
}

class SocketConfigBloc extends Cubit<SocketConfigState> {
  SocketConfigBloc({
    required SocketConnectStore socketConnectStore,
    required MeStore meStore,
  }) : _socketConnectStore = socketConnectStore,
       _meStore = meStore,
       super(SocketConfigState(connection: socketConnectStore.state));

  final SocketConnectStore _socketConnectStore;
  final MeStore _meStore;

  StreamSubscription<SocketConnectState>? _connectionSubscription;

  void start() {
    _connectionSubscription ??= _socketConnectStore.stream.listen(
      _onConnectionChanged,
    );
    emit(state.copyWith(connection: _socketConnectStore.state));
  }

  Future<void> connect(String url) async {
    await _socketConnectStore.connect(SocketConnectConfig(endpoint: url));
  }

  Future<void> disconnect() async {
    await _socketConnectStore.disconnect(reason: 'config page disconnect');
  }

  void updateToken(String token) {
    _meStore.updateToken(token);
  }

  Future<void> sendRaw(String message) async {
    await _socketConnectStore.sendRaw(message);
  }

  void clearConnectionLogs() {
    _socketConnectStore.clearLogs();
  }

  void _onConnectionChanged(SocketConnectState snapshot) {
    emit(state.copyWith(connection: snapshot));
  }

  @override
  Future<void> close() async {
    await _connectionSubscription?.cancel();
    return super.close();
  }
}
