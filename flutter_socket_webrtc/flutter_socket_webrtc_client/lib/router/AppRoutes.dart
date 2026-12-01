import 'package:flutter_socket_webrtc/base/model/socket/SocketChatModels.dart';

const String homeRoutePath = '/';
const String socketHubRoutePath = '/socket';
const String tcpUdpHubRoutePath = '/tcp-udp';
const String tcpLearningRoutePath = '/tcp-learning';
const String udpLearningRoutePath = '/udp-learning';
const String socketLearningRoutePath = '/socket-learning';
const String socketConfigRoutePath = '/socket-page';
const String socketChatRoutePath = '/socket-chat-page';
const String rtcVideoPreviewRoutePath = '/rtc-video-preview-page';
const String rtcVideoCallRoutePath = '/rtc-video-call-page';

String socketChatLocation({String roomId = defaultChatRoomId}) {
  return Uri(
    path: socketChatRoutePath,
    queryParameters: <String, String>{'roomId': roomId},
  ).toString();
}

String rtcVideoCallLocation({String roomId = defaultChatRoomId}) {
  return Uri(
    path: rtcVideoCallRoutePath,
    queryParameters: <String, String>{'roomId': roomId},
  ).toString();
}
