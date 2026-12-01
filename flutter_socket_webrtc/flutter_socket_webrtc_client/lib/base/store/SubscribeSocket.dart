import 'dart:async';

import 'package:injectable/injectable.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketData.dart';
import 'package:flutter_socket_webrtc/base/socket/SocketTopics.dart';
import 'package:flutter_socket_webrtc/base/store/SocketConnectStore.dart';

@singleton
class SubscribeSocket {
  SubscribeSocket({required SocketConnectStore socketConnectStore})
    : _topicStreams = <String, StreamController<SocketData>>{
        for (final String topic in supportedSocketTopics) topic: StreamController<SocketData>.broadcast(),
      } {
    _subscription = socketConnectStore.messages.listen(_handleSocketMessage);
  }

  StreamSubscription<SocketData>? _subscription;
  final Map<String, StreamController<SocketData>> _topicStreams;

  Stream<SocketData> get chatMessages => _streamOf(socketChatTopic);

  Stream<SocketData> get rtcVideoCallMessages => _streamOf(rtcVideoCallTopic);

  Stream<SocketData> get ackMessages => _streamOf(socketAckTopic);

  void _handleSocketMessage(SocketData socketMessage) {
    final String topic = socketMessage.topic.trim();
    if (topic.isEmpty) {
      return;
    }
    final StreamController<SocketData>? topicStream = _topicStreams[topic];
    if (topicStream == null || topicStream.isClosed) {
      return;
    }
    topicStream.add(socketMessage);
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
    for (final StreamController<SocketData> topicStream in _topicStreams.values) {
      await topicStream.close();
    }
    _topicStreams.clear();
  }

  Stream<SocketData> _streamOf(String topic) {
    final StreamController<SocketData>? controller = _topicStreams[topic];
    if (controller == null) {
      throw StateError('未注册的 socket topic: $topic');
    }
    return controller.stream;
  }
}
