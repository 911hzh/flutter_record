import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_socket_webrtc/router/AppRoutes.dart';

class HomeListPage extends StatelessWidget {
  const HomeListPage({super.key});

  @override
  Widget build(BuildContext context) {
    const List<_HomeEntry> entries = <_HomeEntry>[
      _HomeEntry(
        title: 'Socket',
        subtitle: '进入 Socket 功能列表，再选择学习、配置或聊天页面',
        routePath: socketHubRoutePath,
        icon: Icons.hub_outlined,
      ),
      _HomeEntry(
        title: 'TCP / UDP',
        subtitle: '进入 TCP / UDP 学习入口，分别查看连接模型、报文特点与适用场景',
        routePath: tcpUdpHubRoutePath,
        icon: Icons.compare_arrows_outlined,
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Flutter Socket WebRTC')),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[Color(0xFFF5F7FA), Color(0xFFC3CFE2)],
          ),
        ),
        child: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: entries.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final _HomeEntry entry = entries[index];
            return Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => context.push(entry.routePath),
                child: Ink(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 18,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.indigo.shade50,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            entry.icon,
                            color: Colors.indigo,
                            size: 28,
                          ),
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
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.arrow_forward_ios, size: 16),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _HomeEntry {
  final String title;
  final String subtitle;
  final String routePath;
  final IconData icon;

  const _HomeEntry({
    required this.title,
    required this.subtitle,
    required this.routePath,
    required this.icon,
  });
}
