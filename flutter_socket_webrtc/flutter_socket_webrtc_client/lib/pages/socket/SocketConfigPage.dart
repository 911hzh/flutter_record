import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketChatModels.dart';
import 'package:flutter_socket_webrtc/base/socket/SocketTopics.dart';
import 'package:flutter_socket_webrtc/base/store/SocketConnectStore.dart';
import 'package:flutter_socket_webrtc/base/di/injection.dart';
import 'package:flutter_socket_webrtc/base/store/MeStore.dart';
import 'package:flutter_socket_webrtc/pages/socket/SocketConfigBloc.dart';
import 'package:flutter_socket_webrtc/router/AppRoutes.dart';

class SocketConfigPage extends StatefulWidget {
  const SocketConfigPage({super.key});

  @override
  State<SocketConfigPage> createState() => _SocketConfigPageState();
}

class _SocketConfigPageState extends State<SocketConfigPage> {
  late final TextEditingController _wsUrlController;
  late final TextEditingController _wsTokenController;
  late final TextEditingController _wsMessageController;
  late final TextEditingController _chatRoomIdController;

  bool get _isWeb => kIsWeb;

  String get _defaultHost {
    if (_isWeb) {
      return '127.0.0.1';
    }

    return defaultTargetPlatform == TargetPlatform.android ? '10.0.2.2' : '127.0.0.1';
  }

  SocketConnectStore get _socketStore => getIt<SocketConnectStore>();

  @override
  void initState() {
    super.initState();
    _wsUrlController = TextEditingController(text: 'ws://$_defaultHost:8082');
    _wsTokenController = TextEditingController(text: getIt<MeStore>().state.token);
    _wsMessageController = TextEditingController(text: 'hello websocket');
    _chatRoomIdController = TextEditingController(text: defaultChatRoomId);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final String currentEndpoint = _socketStore.state.currentEndpoint;
    if (currentEndpoint.isNotEmpty && _wsUrlController.text != currentEndpoint) {
      _wsUrlController.text = currentEndpoint;
    }
    final String? currentToken = _socketStore.state.currentToken;
    if (currentToken != null && _wsTokenController.text != currentToken) {
      _wsTokenController.text = currentToken;
    }
  }

  @override
  void dispose() {
    _wsUrlController.dispose();
    _wsTokenController.dispose();
    _wsMessageController.dispose();
    _chatRoomIdController.dispose();
    super.dispose();
  }

  void _fillLocalHost() {
    _wsUrlController.text = 'ws://$_defaultHost:8082';
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SocketConfigBloc>(
      create:
          (_) => SocketConfigBloc(
            socketConnectStore: getIt<SocketConnectStore>(),
            meStore: getIt<MeStore>(),
          )..start(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Socket 配置'),
          actions: <Widget>[
            IconButton(
              tooltip: '前往聊天页',
              onPressed: () => context.push(socketChatLocation(roomId: _chatRoomIdController.text.trim())),
              icon: const Icon(Icons.chat_bubble_outline),
            ),
          ],
        ),
        body: BlocBuilder<SocketConfigBloc, SocketConfigState>(
          builder: (context, state) {
            final bool isConnected = state.connection.isConnected;
            final bool isConnecting = state.connection.isConnecting;
            final String selectedToken = state.connection.currentToken ?? getIt<MeStore>().state.token;

            if (_wsTokenController.text != selectedToken) {
              _wsTokenController.value = TextEditingValue(
                text: selectedToken,
                selection: TextSelection.collapsed(offset: selectedToken.length),
              );
            }

            return ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                _buildIntroCard(state),
                const SizedBox(height: 16),
                _buildConnectionSection(context, isConnected, isConnecting),
                const SizedBox(height: 16),
                _buildTokenSection(context, isConnected, isConnecting),
                const SizedBox(height: 16),
                _buildChatRouteSection(context),
                const SizedBox(height: 16),
                _buildRawDebugSection(context, isConnected),
                const SizedBox(height: 16),
                _buildStatusCard(state),
                const SizedBox(height: 16),
                _buildLogSection(
                  title: '连接日志',
                  logs: state.connection.logs,
                  onClear: () => context.read<SocketConfigBloc>().clearConnectionLogs(),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildIntroCard(SocketConfigState state) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.indigo.shade50, borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text('这里专门负责 WebSocket 连接、Token 配置与日志查看。', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          const Text('这里把“Token 配置”和“连接”拆成两个独立步骤，连接时会直接带 token 做鉴权。'),
          const SizedBox(height: 8),
          Text(state.connection.isAuthenticated ? '当前连接已经通过 token 鉴权，可以直接去聊天页继续收发消息。' : '请先配置 token，再点击连接；如果 token 不正确，连接会直接失败。'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              FilledButton.tonal(onPressed: _fillLocalHost, child: Text('一键填入本机地址: $_defaultHost')),
              OutlinedButton(onPressed: () => context.push(socketLearningRoutePath), child: const Text('打开学习页')),
              OutlinedButton(
                onPressed: () => context.push(socketChatLocation(roomId: _chatRoomIdController.text.trim())),
                child: const Text('打开聊天页'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text('Android 模拟器访问本机通常用 10.0.2.2；iOS 模拟器 / macOS / Windows 一般可直接用 127.0.0.1。'),
          if (_isWeb) ...<Widget>[
            const SizedBox(height: 8),
            const Text('当前是 Web 运行环境。依据 Flutter 官方文档，浏览器不能使用 dart:io，所以学习页中的 TCP / UDP 示例会禁用。'),
          ],
        ],
      ),
    );
  }

  Widget _buildConnectionSection(BuildContext context, bool isConnected, bool isConnecting) {
    return _ConfigSection(
      title: '连接配置',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final bool isCompact = constraints.maxWidth < 720;

          if (isCompact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                TextField(
                  controller: _wsUrlController,
                  decoration: const InputDecoration(labelText: 'WebSocket URL', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: <Widget>[
                    FilledButton.tonal(onPressed: _fillLocalHost, child: Text('本机地址: $_defaultHost')),
                    FilledButton(
                      onPressed:
                          isConnected || isConnecting
                              ? null
                              : () => context.read<SocketConfigBloc>().connect(_wsUrlController.text),
                      child: Text(isConnecting ? '连接中...' : '进行连接'),
                    ),
                    OutlinedButton(
                      onPressed:
                          isConnected || isConnecting
                              ? () => context.read<SocketConfigBloc>().disconnect()
                              : null,
                      child: const Text('断开连接'),
                    ),
                  ],
                ),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _wsUrlController,
                  decoration: const InputDecoration(labelText: 'WebSocket URL', border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.tonal(onPressed: _fillLocalHost, child: Text('本机地址: $_defaultHost')),
              const SizedBox(width: 12),
              FilledButton(
                onPressed:
                    isConnected || isConnecting
                        ? null
                        : () => context.read<SocketConfigBloc>().connect(_wsUrlController.text),
                child: Text(isConnecting ? '连接中...' : '进行连接'),
              ),
              const SizedBox(width: 12),
              OutlinedButton(
                onPressed:
                    isConnected || isConnecting
                        ? () => context.read<SocketConfigBloc>().disconnect()
                        : null,
                child: const Text('断开连接'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTokenSection(BuildContext context, bool isConnected, bool isConnecting) {
    return _ConfigSection(
      title: 'Token 配置',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: _wsTokenController,
            decoration: const InputDecoration(
              labelText: '当前 Token',
              helperText: '修改后会同步到 MeStore；已连接时会自动断开并使用新 token 重连',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: <Widget>[
              OutlinedButton(
                onPressed: () {
                  _wsTokenController.text = iosAuthToken;
                },
                child: const Text('选择 iOS_TOKEN'),
              ),
              OutlinedButton(
                onPressed: () {
                  _wsTokenController.text = webAuthToken;
                },
                child: const Text('选择 WEB_TOKEN'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: <Widget>[
              FilledButton(
                onPressed: () => context.read<SocketConfigBloc>().updateToken(_wsTokenController.text),
                child: const Text('更新 Token'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            isConnected || isConnecting
                ? '当前连接存在时，更新 Token 会自动触发断开连接，并使用新 token 重新建立连接。'
                : '当前未连接时，更新 Token 只会修改全局用户信息；下次连接会自动使用新 token。',
            style: TextStyle(color: Colors.grey.shade700, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _buildRawDebugSection(BuildContext context, bool isConnected) {
    return _ConfigSection(
      title: '调试发送',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _buildMessageField(_wsMessageController, 'WebSocket 原始消息'),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed:
                isConnected
                    ? () => context.read<SocketConfigBloc>().sendRaw(_wsMessageController.text)
                    : null,
            child: const Text('发送 WS'),
          ),
        ],
      ),
    );
  }

  Widget _buildChatRouteSection(BuildContext context) {
    return _ConfigSection(
      title: '聊天房间',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: _chatRoomIdController,
            decoration: const InputDecoration(
              labelText: 'Room ID',
              helperText: '聊天页初始化时会显式带入这个 roomId，并只处理该 room 的消息',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.tonal(
            onPressed: () => context.push(socketChatLocation(roomId: _chatRoomIdController.text.trim())),
            child: const Text('带 roomId 打开聊天页'),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusCard(SocketConfigState state) {
    return _ConfigSection(
      title: '当前状态',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _buildStatusChip('连接状态', state.connection.isConnected ? '已连接' : '未连接'),
              _buildStatusChip('连接过程', state.connection.isConnecting ? '连接中' : '空闲'),
              _buildStatusChip('鉴权状态', state.connection.isAuthenticated ? '已通过' : '未通过'),
              _buildStatusChip('当前 Token', state.connection.currentToken ?? _wsTokenController.text),
              _buildStatusChip('聊天 Topic', socketChatTopic),
            ],
          ),
          const SizedBox(height: 16),
          SelectableText(
            state.connection.currentEndpoint.isEmpty ? _wsUrlController.text : state.connection.currentEndpoint,
            style: const TextStyle(height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildLogSection({
    required String title,
    required List<String> logs,
    required VoidCallback onClear,
  }) {
    return _ConfigSection(
      title: title,
      trailing: TextButton.icon(
        onPressed: logs.isEmpty ? null : onClear,
        icon: const Icon(Icons.delete_outline, size: 18),
        label: const Text('清空'),
      ),
      child: _buildLogPanel(logs),
    );
  }

  Widget _buildMessageField(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
      maxLines: 2,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
    );
  }

  Widget _buildStatusChip(String label, String value) {
    return Chip(label: Text('$label: $value'));
  }

  Widget _buildLogPanel(List<String> logs) {
    return Container(
      width: double.infinity,
      height: 240,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(12)),
      child:
          logs.isEmpty
              ? const Align(
                alignment: Alignment.topLeft,
                child: Text('日志会显示在这里', style: TextStyle(color: Colors.white70)),
              )
              : ListView.separated(
                itemCount: logs.length,
                separatorBuilder: (_, __) => const Divider(height: 10, color: Colors.white12),
                itemBuilder: (_, int index) {
                  return Text(logs[index], style: const TextStyle(color: Colors.white, fontFamily: 'monospace'));
                },
              ),
    );
  }
}

class _ConfigSection extends StatelessWidget {
  const _ConfigSection({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: <BoxShadow>[
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 18, offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}
