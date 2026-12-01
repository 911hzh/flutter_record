import 'package:flutter/material.dart';

class UdpLearningPage extends StatelessWidget {
  const UdpLearningPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('UDP 学习')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const <Widget>[
          _IntroCard(
            title: 'UDP 是什么',
            description:
                'UDP 也是传输层协议，但它强调轻量和低时延。它不建立连接，发送方直接把一个个报文发出去，接收方按 datagram 读取，所以天然保留单个报文边界。',
          ),
          SizedBox(height: 16),
          _LearningSection(
            title: '核心特点',
            bullets: <String>[
              '无连接，不需要先握手再传输。',
              '不保证一定送达，也不保证顺序。',
              '面向报文，单个数据报边界天然保留。',
              '协议头更轻，开销通常比 TCP 小。',
            ],
          ),
          SizedBox(height: 16),
          _LearningSection(
            title: '通信时会发生什么',
            bullets: <String>[
              '发送端知道目标 IP 和端口后，可以直接发送数据报。',
              '网络层尽力转发，但中途可能丢包、乱序或重复。',
              '接收端每次读取的是一个完整 datagram，而不是连续字节流。',
              '如果业务需要可靠性，需要在应用层自己补确认、重传或纠错机制。',
            ],
          ),
          SizedBox(height: 16),
          _LearningSection(
            title: '适合哪些场景',
            bullets: <String>[
              '音视频通话、实时互动、在线游戏状态同步。',
              '广播、组播、局域网设备发现。',
              '更看重时延，而不是每一条数据都必须到达的场景。',
            ],
          ),
          SizedBox(height: 16),
          _LearningSection(
            title: '学习时重点关注',
            bullets: <String>[
              '为什么 UDP 更轻量，但对业务约束也更多。',
              '什么场景下允许偶发丢包，什么场景下绝对不能丢。',
              '报文边界保留和 TCP 字节流模型有什么本质区别。',
              '实时音视频里为什么常常以 UDP 为基础，再叠加自己的可靠性策略。',
            ],
          ),
        ],
      ),
    );
  }
}

class _IntroCard extends StatelessWidget {
  const _IntroCard({required this.title, required this.description});

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Text(description, style: const TextStyle(height: 1.5)),
        ],
      ),
    );
  }
}

class _LearningSection extends StatelessWidget {
  const _LearningSection({required this.title, required this.bullets});

  final String title;
  final List<String> bullets;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          for (final String bullet in bullets) ...<Widget>[
            Text('• $bullet', style: const TextStyle(height: 1.5)),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}
