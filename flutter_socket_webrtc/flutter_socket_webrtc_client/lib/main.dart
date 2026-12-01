import 'package:flutter/material.dart';
import 'package:flutter_socket_webrtc/common/SocketOverlayHost.dart';
import 'package:flutter_socket_webrtc/base/di/injection.dart';
import 'package:flutter_socket_webrtc/base/store/SocketConnectStore.dart';
import 'package:flutter_socket_webrtc/base/store/SubscribeSocket.dart';
import 'package:flutter_socket_webrtc/pages/ChatVideoPage/RTCVideoCallSessionStore.dart';
import 'package:flutter_socket_webrtc/router/AppRouter.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  debugPrint('App launch URL: ${Uri.base}');
  configureDependencies();
  getIt<SocketConnectStore>();
  getIt<SubscribeSocket>();
  getIt<RTCVideoCallSessionStore>();
  runApp(const FlutterSocketWebRtcApp());
}

class FlutterSocketWebRtcApp extends StatelessWidget {
  const FlutterSocketWebRtcApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Flutter Socket WebRTC',
      routerConfig: appRouter,
      builder: (context, child) {
        return SocketOverlayHost(child: child ?? const SizedBox.shrink());
      },
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo)),
    );
  }
}
