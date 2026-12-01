import 'package:flutter/material.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketChatModels.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_socket_webrtc/router/AppRoutes.dart';

class SocketHubPage extends StatelessWidget {
  const SocketHubPage({super.key});

  @override
  Widget build(BuildContext context) {
    final List<_SocketHubEntry> entries = <_SocketHubEntry>[
      _SocketHubEntry(
        title: 'Socket 学习',
        subtitle: '查看 TCP / UDP / WebSocket 的原理说明和基础示例',
        routePath: socketLearningRoutePath,
        icon: Icons.school_outlined,
      ),
      _SocketHubEntry(
        title: 'Socket 配置',
        subtitle: '配置 WebSocket URL、Token、Topic，查看连接状态和日志',
        routePath: socketConfigRoutePath,
        icon: Icons.settings_input_component_outlined,
      ),
      _SocketHubEntry(
        title: 'Socket 聊天',
        subtitle: '进入纯聊天页面，基于已建立的连接和认证直接收发消息',
        routePath: socketChatLocation(roomId: defaultChatRoomId),
        icon: Icons.chat_bubble_outline,
      ),
      _SocketHubEntry(
        title: 'WebRTC 本地预览',
        subtitle: '不经过 Socket，直接验证 flutter_webrtc 是否能采集并渲染本地视频',
        routePath: rtcVideoPreviewRoutePath,
        icon: Icons.video_camera_front_outlined,
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Socket')),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: entries.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (BuildContext context, int index) {
          final _SocketHubEntry entry = entries[index];
          return Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => context.push(entry.routePath),
              child: Ink(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: Colors.indigo.shade50,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(entry.icon, color: Colors.indigo),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              entry.title,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              entry.subtitle,
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.arrow_forward_ios, size: 16),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SocketHubEntry {
  const _SocketHubEntry({
    required this.title,
    required this.subtitle,
    required this.routePath,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final String routePath;
  final IconData icon;
}
