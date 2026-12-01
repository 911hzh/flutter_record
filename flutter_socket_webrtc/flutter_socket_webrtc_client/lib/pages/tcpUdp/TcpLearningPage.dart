import 'package:flutter/material.dart';

class TcpLearningPage extends StatelessWidget {
  const TcpLearningPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('TCP 学习')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const <Widget>[
          _IntroCard(
            title: 'TCP 是什么',
            description:
                'TCP 是传输层协议，强调连接、可靠性和顺序性。应用层看到的是一条连续的字节流，所以发送端写了几次，并不等于接收端就会按几条消息收到。',
          ),
          SizedBox(height: 16),
          _LearningSection(
            title: '核心特点',
            bullets: <String>[
              '面向连接，通信前要先建立连接。',
              '可靠传输，协议层会处理重传、确认、校验等机制。',
              '保证顺序，先发的数据通常会先到达应用层。',
              '面向字节流，业务层常常需要自己定义消息边界。',
            ],
          ),
          SizedBox(height: 16),
          _LearningSection(
            title: '建立连接时会发生什么',
            bullets: <String>[
              '客户端先发起连接请求。',
              '服务端确认可以建立连接后返回响应。',
              '双方确认完成后，连接才真正可用。',
              '连接建立后，双方都可以持续读写这条连接上的字节流。',
            ],
          ),
          SizedBox(height: 16),
          _LearningSection(
            title: '适合哪些场景',
            bullets: <String>[
              '即时通信里要求消息可靠送达的文本聊天。',
              '文件传输、数据库连接、HTTP / HTTPS。',
              '对数据完整性、顺序性要求高的业务。',
            ],
          ),
          SizedBox(height: 16),
          _LearningSection(
            title: '学习时重点关注',
            bullets: <String>[
              '为什么 TCP 需要连接，而 UDP 不需要。',
              '为什么 TCP 明明发了两次，接收端可能一次读到。',
              '业务协议如何解决拆包、粘包和消息边界问题。',
              '可靠传输的代价通常是更高的时延和更重的状态维护。',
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
        color: Colors.blue.shade50,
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
