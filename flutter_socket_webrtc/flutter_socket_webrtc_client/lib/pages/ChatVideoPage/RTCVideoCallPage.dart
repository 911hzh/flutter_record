import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:flutter_socket_webrtc/base/di/injection.dart';
import 'package:flutter_socket_webrtc/base/model/socket/RTCVideoCallModels.dart';
import 'package:flutter_socket_webrtc/pages/ChatVideoPage/RTCVideoCallSessionStore.dart';
import 'package:flutter_socket_webrtc/router/AppRouter.dart';
import 'package:flutter_socket_webrtc/router/AppRoutes.dart';

class RTCVideoCallPage extends StatelessWidget {
  const RTCVideoCallPage({super.key, required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context) {
    final RTCVideoCallSessionStore sessionStore = getIt<RTCVideoCallSessionStore>();
    sessionStore.bindRoomId(roomId);
    sessionStore.start();
    return BlocProvider<RTCVideoCallSessionStore>.value(
      value: sessionStore,
      child: _RTCVideoCallView(roomId: roomId),
    );
  }
}

class _RTCVideoCallView extends StatefulWidget {
  const _RTCVideoCallView({required this.roomId});

  final String roomId;

  @override
  State<_RTCVideoCallView> createState() => _RTCVideoCallViewState();
}

class _RTCVideoCallViewState extends State<_RTCVideoCallView> {
  bool _isLeavingPage = false;

  @override
  Widget build(BuildContext context) {
    final RTCVideoCallSessionStore sessionStore = context.read<RTCVideoCallSessionStore>();

    return WillPopScope(
      onWillPop: _handleExit,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: BlocBuilder<RTCVideoCallSessionStore, RTCVideoCallSessionState>(
          builder: (context, state) {
            return Stack(
              children: <Widget>[
                Positioned.fill(child: _buildRemoteArea(state, sessionStore)),
                Positioned(top: 0, left: 0, right: 0, child: _buildTopOverlay(context, state)),
                if (sessionStore.hasLocalVideo) Positioned(top: 92, right: 16, child: _buildLocalPreview(sessionStore)),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 36,
                  child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[_buildControls(context, state)]),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<bool> _handleExit() async {
    if (_isLeavingPage) {
      return false;
    }
    _isLeavingPage = true;
    try {
      await context.read<RTCVideoCallSessionStore>().leavePage();
      if (mounted) {
        if (appRouter.canPop()) {
          appRouter.pop();
        } else {
          appRouter.go(homeRoutePath);
        }
      }
    } finally {
      _isLeavingPage = false;
    }
    return false;
  }

  Widget _buildRemoteArea(RTCVideoCallSessionState state, RTCVideoCallSessionStore sessionStore) {
    if (sessionStore.hasRemoteVideo) {
      return RTCVideoView(sessionStore.remoteRenderer, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover);
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF2B2F36), Color(0xFF16181C)],
        ),
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 108,
            height: 108,
            decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(54)),
            child: const Icon(Icons.person, color: Colors.white70, size: 60),
          ),
          const SizedBox(height: 20),
          Text(
            state.peerToken ?? (state.roomId == null ? '视频通话' : 'room ${state.roomId} 视频通话'),
            style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          Text(
            state.statusMessage,
            style: const TextStyle(color: Colors.white70, fontSize: 16),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildTopOverlay(BuildContext context, RTCVideoCallSessionState state) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Row(
          children: <Widget>[
            _TopOverlayButton(icon: Icons.arrow_back_ios_new, onTap: _handleExit),
            const Spacer(),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  state.peerToken ?? '视频通话',
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(state.statusMessage, style: const TextStyle(color: Colors.white70, fontSize: 13)),
              ],
            ),
            const Spacer(),
            _TopOverlayButton(icon: Icons.bug_report_outlined, onTap: () => _showLogsSheet(context, state)),
          ],
        ),
      ),
    );
  }

  Widget _buildLocalPreview(RTCVideoCallSessionStore sessionStore) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        width: 120,
        height: 180,
        child: RTCVideoView(
          sessionStore.localRenderer,
          mirror: true,
          objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
        ),
      ),
    );
  }

  Widget _buildControls(BuildContext context, RTCVideoCallSessionState state) {
    final RTCVideoCallSessionStore sessionStore = context.read<RTCVideoCallSessionStore>();
    switch (state.phase) {
      case RTCVideoCallPhase.idle:
      case RTCVideoCallPhase.ended:
      case RTCVideoCallPhase.rejected:
      case RTCVideoCallPhase.busy:
      case RTCVideoCallPhase.timeout:
      case RTCVideoCallPhase.failed:
        return FilledButton.icon(
          onPressed: () => sessionStore.startOutgoingCall(roomId: widget.roomId),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF07C160),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          ),
          icon: const Icon(Icons.videocam),
          label: const Text('发起视频通话'),
        );
      case RTCVideoCallPhase.outgoing:
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            FilledButton.icon(
              onPressed: sessionStore.cancelOutgoingCall,
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              icon: const Icon(Icons.call_end),
              label: const Text('取消'),
            ),
          ],
        );
      case RTCVideoCallPhase.incoming:
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            FilledButton.icon(
              onPressed: sessionStore.rejectIncomingCall,
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              icon: const Icon(Icons.call_end),
              label: const Text('取消'),
            ),
            const SizedBox(width: 12),
            FilledButton.icon(
              onPressed: sessionStore.acceptIncomingCall,
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF07C160)),
              icon: const Icon(Icons.call),
              label: const Text('接听'),
            ),
          ],
        );
      case RTCVideoCallPhase.connecting:
      case RTCVideoCallPhase.connected:
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: <Widget>[
            _CircleActionButton(
              icon: state.microphoneEnabled ? Icons.mic : Icons.mic_off,
              label: state.microphoneEnabled ? '静音' : '开麦',
              onPressed: sessionStore.toggleMicrophone,
            ),
            _CircleActionButton(
              icon: state.cameraEnabled ? Icons.videocam : Icons.videocam_off,
              label: state.cameraEnabled ? '关摄像头' : '开摄像头',
              onPressed: sessionStore.toggleCamera,
            ),
            _CircleActionButton(
              icon: Icons.cameraswitch_outlined,
              label: '切换摄像头',
              onPressed: sessionStore.switchCamera,
            ),
            _CircleActionButton(
              icon: Icons.call_end,
              label: '挂断',
              backgroundColor: Colors.red,
              onPressed: sessionStore.hangup,
            ),
          ],
        );
    }
  }

  Future<void> _showLogsSheet(BuildContext context, RTCVideoCallSessionState state) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF111827),
      showDragHandle: true,
      builder: (BuildContext bottomSheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        '通话调试日志',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => context.read<RTCVideoCallSessionStore>().clearLogs(),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('清空'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  height: 260,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child:
                      state.logs.isEmpty
                          ? const Align(
                            alignment: Alignment.topLeft,
                            child: Text('视频通话日志会显示在这里', style: TextStyle(color: Colors.white70)),
                          )
                          : ListView.separated(
                            itemCount: state.logs.length,
                            separatorBuilder: (_, __) => const Divider(height: 8, color: Colors.white12),
                            itemBuilder: (_, int index) {
                              return Text(
                                state.logs[index],
                                style: const TextStyle(color: Colors.white, fontFamily: 'monospace', fontSize: 12),
                              );
                            },
                          ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TopOverlayButton extends StatelessWidget {
  const _TopOverlayButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Ink(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.28), borderRadius: BorderRadius.circular(20)),
        child: Icon(icon, color: Colors.white),
      ),
    );
  }
}

class _CircleActionButton extends StatelessWidget {
  const _CircleActionButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.backgroundColor = Colors.white12,
  });

  final IconData icon;
  final String label;
  final Future<void> Function() onPressed;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        InkWell(
          borderRadius: BorderRadius.circular(36),
          onTap: onPressed,
          child: Ink(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: backgroundColor, borderRadius: BorderRadius.circular(32)),
            child: Icon(icon, color: Colors.white),
          ),
        ),
        const SizedBox(height: 8),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
      ],
    );
  }
}
