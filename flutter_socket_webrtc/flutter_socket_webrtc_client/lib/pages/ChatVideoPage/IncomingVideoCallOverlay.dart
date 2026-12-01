import 'package:flutter/material.dart';
import 'package:flutter_socket_webrtc/pages/ChatVideoPage/RTCVideoCallSessionStore.dart';

class IncomingVideoCallOverlay extends StatelessWidget {
  const IncomingVideoCallOverlay({
    super.key,
    required this.state,
    required this.onAccept,
    required this.onDecline,
  });

  final RTCVideoCallSessionState state;
  final Future<void> Function() onAccept;
  final Future<void> Function() onDecline;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Material(
        color: Colors.black.withValues(alpha: 0.45),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                decoration: BoxDecoration(
                  color: const Color(0xFF1F2329),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 24,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 92,
                      height: 92,
                      decoration: BoxDecoration(
                        color: Colors.white12,
                        borderRadius: BorderRadius.circular(46),
                      ),
                      child: const Icon(Icons.person, color: Colors.white70, size: 52),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      state.peerToken ?? (state.roomId == null ? '视频通话' : 'room ${state.roomId}'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      '邀请你进行视频通话',
                      style: TextStyle(color: Colors.white70, fontSize: 15),
                    ),
                    if (state.roomId != null) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        '当前房间: ${state.roomId}',
                        style: const TextStyle(color: Colors.white38, fontSize: 12),
                      ),
                    ],
                    const SizedBox(height: 28),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: onDecline,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white70,
                              side: const BorderSide(color: Colors.white24),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            icon: const Icon(Icons.call_end),
                            label: const Text('取消'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: onAccept,
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF07C160),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            icon: const Icon(Icons.videocam),
                            label: const Text('接听'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
