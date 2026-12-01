import 'package:go_router/go_router.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketChatModels.dart';
import 'package:flutter_socket_webrtc/pages/ChatVideoPage/RTCVideoPreviewPageV2.dart';
import 'package:flutter_socket_webrtc/pages/home/HomeListPage.dart';
import 'package:flutter_socket_webrtc/pages/ChatVideoPage/RTCVideoCallPage.dart';
// import 'package:flutter_socket_webrtc/pages/ChatVideoPage/RTCVideoPreviewPage.dart';
import 'package:flutter_socket_webrtc/pages/socket/SocketChatPage.dart';
import 'package:flutter_socket_webrtc/pages/socket/SocketHubPage.dart';
import 'package:flutter_socket_webrtc/pages/socket/SocketLearningPage.dart';
import 'package:flutter_socket_webrtc/pages/socket/SocketConfigPage.dart';
import 'package:flutter_socket_webrtc/pages/tcpUdp/TcpLearningPage.dart';
import 'package:flutter_socket_webrtc/pages/tcpUdp/TcpUdpHubPage.dart';
import 'package:flutter_socket_webrtc/pages/tcpUdp/UdpLearningPage.dart';
import 'package:flutter_socket_webrtc/router/AppRoutes.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: homeRoutePath,
  routes: <GoRoute>[
    GoRoute(
      path: homeRoutePath,
      builder: (context, state) => const HomeListPage(),
    ),
    GoRoute(
      path: socketHubRoutePath,
      builder: (context, state) => const SocketHubPage(),
    ),
    GoRoute(
      path: tcpUdpHubRoutePath,
      builder: (context, state) => const TcpUdpHubPage(),
    ),
    GoRoute(
      path: tcpLearningRoutePath,
      builder: (context, state) => const TcpLearningPage(),
    ),
    GoRoute(
      path: udpLearningRoutePath,
      builder: (context, state) => const UdpLearningPage(),
    ),
    GoRoute(
      path: socketLearningRoutePath,
      builder: (context, state) => const SocketLearningPage(),
    ),
    GoRoute(
      path: socketConfigRoutePath,
      builder: (context, state) => const SocketConfigPage(),
    ),
    GoRoute(
      path: socketChatRoutePath,
      builder: (context, state) {
        final String roomId =
            (state.uri.queryParameters['roomId'] ?? defaultChatRoomId).trim();
        return SocketChatPage(
          roomId: roomId.isEmpty ? defaultChatRoomId : roomId,
        );
      },
    ),
    GoRoute(
      path: rtcVideoPreviewRoutePath,
      builder: (context, state) => const RTCVideoPreviewPageV2(),
    ),
    GoRoute(
      path: rtcVideoCallRoutePath,
      builder: (context, state) {
        final String roomId =
            (state.uri.queryParameters['roomId'] ?? defaultChatRoomId).trim();
        return RTCVideoCallPage(
          roomId: roomId.isEmpty ? defaultChatRoomId : roomId,
        );
      },
    ),
  ],
);
