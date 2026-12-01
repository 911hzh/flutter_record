import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_socket_webrtc/base/store/SocketConnectStore.dart';
import 'package:flutter_socket_webrtc/base/di/injection.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketConnectState.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketChatModels.dart';
import 'package:flutter_socket_webrtc/base/model/socket/RTCVideoCallModels.dart';
import 'package:flutter_socket_webrtc/pages/ChatVideoPage/IncomingVideoCallOverlay.dart';
import 'package:flutter_socket_webrtc/pages/ChatVideoPage/RTCVideoCallSessionStore.dart';
import 'package:flutter_socket_webrtc/router/AppRoutes.dart';
import 'package:flutter_socket_webrtc/router/AppRouter.dart';

class SocketOverlayHost extends StatelessWidget {
  const SocketOverlayHost({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final SocketConnectStore socketStore = getIt<SocketConnectStore>();
    final RTCVideoCallSessionStore videoCallSession = getIt<RTCVideoCallSessionStore>();

    return Stack(
      children: <Widget>[
        Positioned.fill(child: child),
        ValueListenableBuilder<RouteInformation>(
          valueListenable: appRouter.routeInformationProvider,
          builder: (context, routeInformation, child) {
            final String currentPath =
                routeInformation.uri.path.isEmpty ? homeRoutePath : routeInformation.uri.path;
            final bool isSocketConfigPage = currentPath == socketConfigRoutePath;
            final bool isVideoCallPage = currentPath == rtcVideoCallRoutePath;

            return StreamBuilder<SocketConnectState>(
              stream: socketStore.stream,
              initialData: socketStore.state,
              builder: (context, connectionSnapshot) {
                final SocketConnectState current = connectionSnapshot.data ?? socketStore.state;

                return StreamBuilder<RTCVideoCallSessionState>(
                  stream: videoCallSession.stream,
                  initialData: videoCallSession.state,
                  builder: (context, videoSnapshot) {
                    final RTCVideoCallSessionState videoState =
                        videoSnapshot.data ?? videoCallSession.state;
                    final bool shouldShowIncomingOverlay =
                        videoState.phase == RTCVideoCallPhase.incoming && !isVideoCallPage;

                    return Stack(
                      children: <Widget>[
                        SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Align(
                              alignment: Alignment.topLeft,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: <Widget>[
                                  Row(mainAxisSize: MainAxisSize.max, children: []),
                                  FilledButton.tonal(
                                    onPressed: () {
                                      if (!isSocketConfigPage) {
                                        appRouter.push(socketConfigRoutePath);
                                      }
                                    },
                                    child: Text(current.isConnected ? 'SocketInfo 已连接' : 'SocketInfo'),
                                  ),
                                  if (isSocketConfigPage) ...<Widget>[
                                    const SizedBox(height: 8),
                                    OutlinedButton.icon(
                                      onPressed: () {
                                        if (appRouter.canPop()) {
                                          appRouter.pop();
                                          return;
                                        }
                                        appRouter.go(homeRoutePath);
                                      },
                                      icon: const Icon(Icons.arrow_back),
                                      label: const Text('返回'),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (shouldShowIncomingOverlay)
                          IncomingVideoCallOverlay(
                            state: videoState,
                            onAccept: () async {
                              if (appRouter.routeInformationProvider.value.uri.path !=
                                  rtcVideoCallRoutePath) {
                                unawaited(
                                  appRouter.push(
                                    rtcVideoCallLocation(
                                      roomId: videoState.roomId ?? defaultChatRoomId,
                                    ),
                                  ),
                                );
                              }
                              await videoCallSession.acceptIncomingCall();
                            },
                            onDecline: () async {
                              await videoCallSession.rejectIncomingCall();
                            },
                          ),
                      ],
                    );
                  },
                );
              },
            );
          },
        ),
      ],
    );
  }
}
