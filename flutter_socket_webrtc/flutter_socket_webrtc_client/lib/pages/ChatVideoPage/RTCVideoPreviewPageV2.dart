import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

class RTCVideoPreviewPageV2 extends StatefulWidget {
  const RTCVideoPreviewPageV2({super.key});

  @override
  State<RTCVideoPreviewPageV2> createState() => _RTCVideoPreviewPageV2State();
}

class _RTCVideoPreviewPageV2State extends State<RTCVideoPreviewPageV2> {
  final RTCVideoRenderer renderer = RTCVideoRenderer();
  MediaStream? stream;

  @override
  void initState() {
    super.initState();
    renderer.initialize();
  }

  void startPreview() async {
    final MediaStream stream = await navigator.mediaDevices.getUserMedia(<String, dynamic>{
      'audio': true,
      'video': <String, dynamic>{
        'facingMode': 'user',
        'width': <String, dynamic>{'ideal': 1280},
        'height': <String, dynamic>{'ideal': 720},
      },
    });
    renderer.srcObject = stream;
    this.stream = stream;
    setState(() {});
  }

  void startConnect() async {
    final RTCPeerConnection connection = await createPeerConnection(<String, dynamic>{
      'iceServers': <Map<String, dynamic>>[
        <String, dynamic>{'urls': 'stun:stun.l.google.com:19302'},
      ],
    });
    connection.addStream(stream!);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('WebRTC 本地预览')),
      body: Container(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.max,
            children: [
              const Text('WebRTC 本地预览'),
              const Text('WebRTC 本地预览'),

              Row(
                children: [
                  TextButton(
                    onPressed: () async {
                      startPreview();
                    },
                    child: const Text('开启本地预览'),
                  ),
                ],
              ),
              stream != null
                  ? Container(
                    width: double.infinity,
                    height: 400,
                    child: RTCVideoView(
                      renderer,
                      mirror: true,
                      objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitContain,
                    ),
                  )
                  : const Text('No stream'),
            ],
          ),
        ),
      ),
    );
  }
}
