import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:flutter_socket_webrtc/pages/ChatVideoPage/RTCVideoPreviewBloc.dart';

class RTCVideoPreviewPage extends StatelessWidget {
  const RTCVideoPreviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<RTCVideoPreviewBloc>(
      create: (_) => RTCVideoPreviewBloc(),
      child: const _RTCVideoPreviewView(),
    );
  }
}

class _RTCVideoPreviewView extends StatelessWidget {
  const _RTCVideoPreviewView();

  @override
  Widget build(BuildContext context) {
    final RTCVideoPreviewBloc bloc = context.read<RTCVideoPreviewBloc>();
    return Scaffold(
      appBar: AppBar(title: const Text('WebRTC 本地预览')),
      body: BlocBuilder<RTCVideoPreviewBloc, RTCVideoPreviewState>(
        builder: (BuildContext context, RTCVideoPreviewState state) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              AspectRatio(
                aspectRatio: 9 / 16,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: ColoredBox(
                    color: const Color(0xFF101418),
                    child: state.hasLocalVideo
                        ? RTCVideoView(
                            bloc.localRenderer,
                            mirror: true,
                            objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                          )
                        : const Center(
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 24),
                              child: Text(
                                '点击下方按钮开启本地预览。\n这个页面不依赖 Socket，也不建立 PeerConnection，只用于验证 flutter_webrtc 是否已正确采集本地视频。',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.white70, height: 1.6),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const _InfoCard(
                title: '页面用途',
                content: '用于单独验证 flutter_webrtc 的本地采集和本地渲染链路是否正常，可作为后续学习视频通话前的第一步。',
              ),
              const SizedBox(height: 12),
              _InfoCard(title: '当前状态', content: state.displayMessage),
              const SizedBox(height: 20),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: <Widget>[
                  FilledButton.icon(
                    onPressed: state.isBusy ? null : bloc.startPreview,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('开启预览'),
                  ),
                  FilledButton.icon(
                    onPressed: state.isBusy || !state.hasLocalVideo ? null : bloc.stopPreview,
                    icon: const Icon(Icons.stop_circle_outlined),
                    label: const Text('停止预览'),
                  ),
                  FilledButton.icon(
                    onPressed: !state.hasLocalVideo ? null : bloc.toggleMicrophone,
                    icon: Icon(state.microphoneEnabled ? Icons.mic : Icons.mic_off),
                    label: Text(state.microphoneEnabled ? '静音' : '开麦'),
                  ),
                  FilledButton.icon(
                    onPressed: !state.hasLocalVideo ? null : bloc.toggleCamera,
                    icon: Icon(state.cameraEnabled ? Icons.videocam : Icons.videocam_off),
                    label: Text(state.cameraEnabled ? '关摄像头' : '开摄像头'),
                  ),
                  FilledButton.icon(
                    onPressed: !state.hasLocalVideo ? null : bloc.switchCamera,
                    icon: const Icon(Icons.cameraswitch_outlined),
                    label: const Text('切换摄像头'),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.content});

  final String title;
  final String content;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(content, style: const TextStyle(height: 1.6)),
          ],
        ),
      ),
    );
  }
}
