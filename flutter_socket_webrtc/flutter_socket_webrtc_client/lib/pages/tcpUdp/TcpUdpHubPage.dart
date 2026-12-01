import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_socket_webrtc/router/AppRoutes.dart';

class TcpUdpHubPage extends StatelessWidget {
  const TcpUdpHubPage({super.key});

  @override
  Widget build(BuildContext context) {
    const List<_ProtocolEntry> entries = <_ProtocolEntry>[
      _ProtocolEntry(
        title: 'TCP 学习',
        subtitle: '查看 TCP 的连接建立、可靠传输、字节流与典型业务场景',
        routePath: tcpLearningRoutePath,
        icon: Icons.cable_outlined,
      ),
      _ProtocolEntry(
        title: 'UDP 学习',
        subtitle: '查看 UDP 的无连接通信、报文边界、低时延特点与常见场景',
        routePath: udpLearningRoutePath,
        icon: Icons.wifi_tethering_outlined,
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('TCP / UDP')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.indigo.shade50,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              '先分别理解 TCP 和 UDP 的通信模型，再回到 Socket 示例页结合代码与日志一起看，会更容易把抽象概念和实际行为对应起来。',
              style: TextStyle(height: 1.5),
            ),
          ),
          const SizedBox(height: 16),
          ...entries.map(
            (_ProtocolEntry entry) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Material(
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
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProtocolEntry {
  const _ProtocolEntry({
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
