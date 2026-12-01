import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class SocketLearningPage extends StatefulWidget {
  const SocketLearningPage({super.key});

  @override
  State<SocketLearningPage> createState() => _SocketLearningPageState();
}

class _SocketLearningPageState extends State<SocketLearningPage> {
  late final TextEditingController _tcpHostController;
  late final TextEditingController _tcpPortController;
  late final TextEditingController _tcpMessageController;

  late final TextEditingController _udpHostController;
  late final TextEditingController _udpPortController;
  late final TextEditingController _udpMessageController;

  final List<String> _tcpLogs = <String>[];
  final List<String> _udpLogs = <String>[];

  Socket? _tcpSocket;
  StreamSubscription<List<int>>? _tcpSubscription;
  bool _tcpConnecting = false;

  RawDatagramSocket? _udpSocket;
  StreamSubscription<RawSocketEvent>? _udpSubscription;

  bool get _isWeb => kIsWeb;

  String get _defaultHost {
    if (_isWeb) {
      return '127.0.0.1';
    }

    return defaultTargetPlatform == TargetPlatform.android
        ? '10.0.2.2'
        : '127.0.0.1';
  }

  bool get _tcpConnected => _tcpSocket != null;
  bool get _udpBound => _udpSocket != null;

  @override
  void initState() {
    super.initState();
    _tcpHostController = TextEditingController(text: _defaultHost);
    _tcpPortController = TextEditingController(text: '9001');
    _tcpMessageController = TextEditingController(text: 'hello tcp');

    _udpHostController = TextEditingController(text: _defaultHost);
    _udpPortController = TextEditingController(text: '9002');
    _udpMessageController = TextEditingController(text: 'hello udp');
  }

  @override
  void dispose() {
    _disconnectTcp();
    _closeUdp();
    _tcpHostController.dispose();
    _tcpPortController.dispose();
    _tcpMessageController.dispose();
    _udpHostController.dispose();
    _udpPortController.dispose();
    _udpMessageController.dispose();
    super.dispose();
  }

  Future<void> _connectTcp() async {
    if (_isWeb) {
      _appendLog(_tcpLogs, 'TCP', 'Flutter Web 不支持 dart:io Socket，无法使用 TCP 示例');
      return;
    }

    if (_tcpConnected || _tcpConnecting) {
      return;
    }

    final String host = _tcpHostController.text.trim();
    final int? port = int.tryParse(_tcpPortController.text.trim());
    if (host.isEmpty || port == null) {
      _appendLog(_tcpLogs, 'TCP', '请输入合法的 host / port');
      return;
    }

    setState(() {
      _tcpConnecting = true;
    });
    _appendLog(_tcpLogs, 'TCP', '开始连接 $host:$port');

    try {
      final Socket socket = await Socket.connect(
        host,
        port,
        timeout: const Duration(seconds: 5),
      );
      socket.setOption(SocketOption.tcpNoDelay, true);

      _tcpSubscription = socket.listen(
        (data) {
          final String message = utf8.decode(data);
          _appendLog(_tcpLogs, 'TCP <-', message.trimRight());
        },
        onError: (Object error) {
          _appendLog(_tcpLogs, 'TCP', '连接异常: $error');
          _clearTcpState();
        },
        onDone: () {
          _appendLog(_tcpLogs, 'TCP', '服务端关闭了连接');
          _clearTcpState();
        },
        cancelOnError: true,
      );

      if (!mounted) {
        socket.destroy();
        return;
      }

      setState(() {
        _tcpSocket = socket;
        _tcpConnecting = false;
      });
      _appendLog(
        _tcpLogs,
        'TCP',
        '连接成功。TCP 是面向连接、可靠、有序的字节流，所以这里需要先 connect 再 send。',
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _tcpConnecting = false;
      });
      _appendLog(_tcpLogs, 'TCP', '连接失败: $error');
    }
  }

  void _sendTcp() {
    final Socket? socket = _tcpSocket;
    if (socket == null) {
      _appendLog(_tcpLogs, 'TCP', '请先建立连接');
      return;
    }

    final String message = _tcpMessageController.text.trim();
    if (message.isEmpty) {
      _appendLog(_tcpLogs, 'TCP', '消息不能为空');
      return;
    }

    socket.writeln(message);
    _appendLog(_tcpLogs, 'TCP ->', message);
  }

  void _disconnectTcp() {
    _tcpSubscription?.cancel();
    _tcpSubscription = null;
    _tcpSocket?.destroy();
    _clearTcpState();
  }

  void _clearTcpState() {
    if (!mounted) {
      _tcpSocket = null;
      _tcpConnecting = false;
      return;
    }

    setState(() {
      _tcpSocket = null;
      _tcpConnecting = false;
    });
  }

  Future<void> _bindUdp() async {
    if (_isWeb) {
      _appendLog(
        _udpLogs,
        'UDP',
        'Flutter Web 不支持 dart:io RawDatagramSocket，无法使用 UDP 示例',
      );
      return;
    }

    if (_udpBound) {
      return;
    }

    _appendLog(_udpLogs, 'UDP', '开始绑定本地端口，准备接收服务端回包');
    try {
      final RawDatagramSocket socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        0,
      );
      socket.readEventsEnabled = true;

      _udpSubscription = socket.listen(
        (event) {
          if (event == RawSocketEvent.read) {
            Datagram? datagram = socket.receive();
            while (datagram != null) {
              final String message = utf8.decode(datagram.data);
              _appendLog(
                _udpLogs,
                'UDP <-',
                '${datagram.address.address}:${datagram.port} ${message.trimRight()}',
              );
              datagram = socket.receive();
            }
          }
        },
        onError: (Object error) {
          _appendLog(_udpLogs, 'UDP', '监听异常: $error');
          _clearUdpState();
        },
        onDone: () {
          _appendLog(_udpLogs, 'UDP', 'UDP Socket 已关闭');
          _clearUdpState();
        },
      );

      if (!mounted) {
        socket.close();
        return;
      }

      setState(() {
        _udpSocket = socket;
      });
      _appendLog(
        _udpLogs,
        'UDP',
        '绑定成功，本地端口 ${socket.port}。UDP 是无连接的，所以 send 前不需要握手。',
      );
    } catch (error) {
      _appendLog(_udpLogs, 'UDP', '绑定失败: $error');
    }
  }

  void _sendUdp() {
    final RawDatagramSocket? socket = _udpSocket;
    if (socket == null) {
      _appendLog(_udpLogs, 'UDP', '请先点击“绑定 UDP”');
      return;
    }

    final String host = _udpHostController.text.trim();
    final int? port = int.tryParse(_udpPortController.text.trim());
    final String message = _udpMessageController.text.trim();
    if (host.isEmpty || port == null) {
      _appendLog(_udpLogs, 'UDP', '请输入合法的 host / port');
      return;
    }
    if (message.isEmpty) {
      _appendLog(_udpLogs, 'UDP', '消息不能为空');
      return;
    }

    final int sent = socket.send(
      utf8.encode(message),
      InternetAddress(host),
      port,
    );
    _appendLog(_udpLogs, 'UDP ->', '$host:$port $message (发送 $sent bytes)');
  }

  void _closeUdp() {
    _udpSubscription?.cancel();
    _udpSubscription = null;
    _udpSocket?.close();
    _clearUdpState();
  }

  void _clearUdpState() {
    if (!mounted) {
      _udpSocket = null;
      return;
    }

    setState(() {
      _udpSocket = null;
    });
  }

  void _appendLog(List<String> logs, String tag, String message) {
    final TimeOfDay now = TimeOfDay.now();
    final String line =
        '[${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}] $tag $message';

    if (!mounted) {
      logs.add(line);
      if (logs.length > 80) {
        logs.removeAt(0);
      }
      return;
    }

    setState(() {
      logs.add(line);
      if (logs.length > 80) {
        logs.removeAt(0);
      }
    });
  }

  void _fillLocalHost() {
    _tcpHostController.text = _defaultHost;
    _udpHostController.text = _defaultHost;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Socket 学习')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _buildGuideCard(),
          const SizedBox(height: 16),
          _buildTcpSection(),
          const SizedBox(height: 16),
          _buildUdpSection(),
          const SizedBox(height: 16),
          _buildWebSocketSection(),
        ],
      ),
    );
  }

  Widget _buildGuideCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Colors.indigo.shade50,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            '这里保留协议学习与基础示例，业务连接参数请到 Socket 配置页填写。',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          const Text('1. TCP: 面向连接、可靠传输、有序，但它传的是字节流。'),
          const Text('2. UDP: 无连接、尽力而为、保留报文边界，更轻量。'),
          const Text('3. WebSocket: 建立在 TCP 之上，更适合业务里的双向消息。'),
          const SizedBox(height: 12),
          FilledButton.tonal(
            onPressed: _fillLocalHost,
            child: Text('一键填入本机地址: $_defaultHost'),
          ),
          const SizedBox(height: 8),
          const Text(
            'Android 模拟器访问本机通常用 10.0.2.2；iOS 模拟器 / macOS / Windows 一般可直接用 127.0.0.1。',
          ),
          if (_isWeb) ...<Widget>[
            const SizedBox(height: 8),
            const Text(
              '当前是 Web 运行环境。依据 Flutter 官方文档，浏览器不能使用 dart:io，所以 TCP / UDP 示例会禁用。',
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTcpSection() {
    return _ProtocolSection(
      title: 'TCP 示例',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _buildTheoryCard(
            title: 'TCP 核心特点',
            bullets: const <String>[
              '基于连接，通信前必须先 connect。',
              '可靠、有序，适合聊天、文件传输、数据库协议。',
              '它是字节流，没有天然的消息边界，所以业务层常要自己做分包。',
            ],
            color: Colors.blue.shade50,
          ),
          const SizedBox(height: 16),
          _buildHostPortRow(_tcpHostController, _tcpPortController),
          const SizedBox(height: 12),
          _buildMessageField(_tcpMessageController, 'TCP 消息'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: <Widget>[
              FilledButton(
                onPressed: _isWeb || _tcpConnecting ? null : _connectTcp,
                child: Text(
                  _tcpConnecting
                      ? '连接中...'
                      : (_tcpConnected ? '已连接' : '连接 TCP'),
                ),
              ),
              OutlinedButton(
                onPressed: _isWeb ? null : (_tcpConnected ? _sendTcp : null),
                child: const Text('发送 TCP'),
              ),
              OutlinedButton(
                onPressed: _isWeb ? null : (_tcpConnected ? _disconnectTcp : null),
                child: const Text('断开 TCP'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildStatusChip('连接状态', _tcpConnected ? '已连接' : '未连接'),
          const SizedBox(height: 16),
          _buildLogPanel(_tcpLogs),
        ],
      ),
    );
  }

  Widget _buildUdpSection() {
    return _ProtocolSection(
      title: 'UDP 示例',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _buildTheoryCard(
            title: 'UDP 核心特点',
            bullets: const <String>[
              '无连接，不需要握手，直接 send。',
              '不保证必达、不保证顺序，但单个 datagram 保留消息边界。',
              '适合语音、视频、实时状态广播等更看重时延的场景。',
            ],
            color: Colors.orange.shade50,
          ),
          const SizedBox(height: 16),
          _buildHostPortRow(_udpHostController, _udpPortController),
          const SizedBox(height: 12),
          _buildMessageField(_udpMessageController, 'UDP 报文'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: <Widget>[
              FilledButton(
                onPressed: _isWeb || _udpBound ? null : _bindUdp,
                child: Text(_udpBound ? '已绑定 UDP' : '绑定 UDP'),
              ),
              OutlinedButton(
                onPressed: _isWeb ? null : (_udpBound ? _sendUdp : null),
                child: const Text('发送 UDP'),
              ),
              OutlinedButton(
                onPressed: _isWeb ? null : (_udpBound ? _closeUdp : null),
                child: const Text('关闭 UDP'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildStatusChip(
            '本地监听端口',
            _udpBound ? '${_udpSocket?.port ?? '-'}' : '未绑定',
          ),
          const SizedBox(height: 16),
          _buildLogPanel(_udpLogs),
        ],
      ),
    );
  }

  Widget _buildWebSocketSection() {
    return _ProtocolSection(
      title: 'WebSocket 说明',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _buildTheoryCard(
            title: 'WebSocket 为什么常见',
            bullets: const <String>[
              '底层依赖 TCP，所以它保留了可靠、有序的特性。',
              '它提供更明确的消息语义和双向通信接口，比裸 TCP 更适合前后端实时交互。',
              '常见于 IM、推送、协同编辑、行情订阅。',
            ],
            color: Colors.green.shade50,
          ),
          const SizedBox(height: 12),
          const Text(
            '连接地址、Token、Topic、日志以及认证状态已经拆到单独的 Socket 配置页，避免学习内容和业务配置重复混在一起。',
            style: TextStyle(height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildTheoryCard({
    required String title,
    required List<String> bullets,
    required Color color,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          for (final String bullet in bullets) ...<Widget>[
            Text('• $bullet'),
            const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }

  Widget _buildHostPortRow(
    TextEditingController hostController,
    TextEditingController portController,
  ) {
    return Row(
      children: <Widget>[
        Expanded(
          flex: 3,
          child: TextField(
            controller: hostController,
            decoration: const InputDecoration(
              labelText: 'Host',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TextField(
            controller: portController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Port',
              border: OutlineInputBorder(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMessageField(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
      maxLines: 2,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    );
  }

  Widget _buildStatusChip(String label, String value) {
    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[Text('$label:'), Chip(label: Text(value))],
    );
  }

  Widget _buildLogPanel(List<String> logs) {
    return Container(
      width: double.infinity,
      height: 220,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black87,
        borderRadius: BorderRadius.circular(12),
      ),
      child: logs.isEmpty
          ? const Align(
              alignment: Alignment.topLeft,
              child: Text(
                '日志会显示在这里',
                style: TextStyle(color: Colors.white70),
              ),
            )
          : ListView.separated(
              itemCount: logs.length,
              separatorBuilder: (_, __) =>
                  const Divider(height: 10, color: Colors.white12),
              itemBuilder: (_, int index) {
                return Text(
                  logs[index],
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'monospace',
                  ),
                );
              },
            ),
    );
  }
}

class _ProtocolSection extends StatelessWidget {
  const _ProtocolSection({required this.title, required this.child});

  final String title;
  final Widget child;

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
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}
