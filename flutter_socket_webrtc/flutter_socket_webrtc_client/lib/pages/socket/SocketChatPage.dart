import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_socket_webrtc/base/di/injection.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketChatModels.dart';
import 'package:flutter_socket_webrtc/base/store/SocketConnectStore.dart';
import 'package:flutter_socket_webrtc/base/store/SubscribeSocket.dart';
import 'package:flutter_socket_webrtc/pages/socket/SocketChatBloc.dart';
import 'package:flutter_socket_webrtc/router/AppRouter.dart';
import 'package:flutter_socket_webrtc/router/AppRoutes.dart';

class SocketChatPage extends StatefulWidget {
  const SocketChatPage({super.key, required this.roomId});

  final String roomId;

  @override
  State<SocketChatPage> createState() => _SocketChatPageState();
}

class _AckMockPreset {
  const _AckMockPreset({
    required this.label,
    this.serverDelayMs,
    this.receiverDelayMs,
    this.dropServerAckCount,
    this.dropReceiverAckCount,
  });

  final String label;
  final int? serverDelayMs;
  final int? receiverDelayMs;
  final int? dropServerAckCount;
  final int? dropReceiverAckCount;
}

class _SocketChatPageState extends State<SocketChatPage> {
  late final TextEditingController _messageController;
  late final TextEditingController _serverDelayController;
  late final TextEditingController _receiverDelayController;
  late final TextEditingController _dropServerAckCountController;
  late final TextEditingController _dropReceiverAckCountController;
  final ScrollController _messageScrollController = ScrollController();
  bool _isLogPanelVisible = false;
  bool _isAckMockPanelVisible = false;
  static const List<_AckMockPreset> _ackMockPresets = <_AckMockPreset>[
    _AckMockPreset(label: '慢 ACK 3s', serverDelayMs: 3000),
    _AckMockPreset(label: '重试成功 8s', serverDelayMs: 8000),
    _AckMockPreset(label: '丢 1 次 ACK', dropServerAckCount: 1),
    _AckMockPreset(label: '接收 ACK 慢 8s', receiverDelayMs: 8000),
    _AckMockPreset(label: '丢 1 次接收 ACK', dropReceiverAckCount: 1),
    _AckMockPreset(label: '超时失败', dropServerAckCount: 999),
  ];

  @override
  void initState() {
    super.initState();
    _messageController = TextEditingController();
    _serverDelayController = TextEditingController();
    _receiverDelayController = TextEditingController();
    _dropServerAckCountController = TextEditingController();
    _dropReceiverAckCountController = TextEditingController();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _serverDelayController.dispose();
    _receiverDelayController.dispose();
    _dropServerAckCountController.dispose();
    _dropReceiverAckCountController.dispose();
    _messageScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SocketChatBloc>(
      create:
          (_) => SocketChatBloc(
            roomId: widget.roomId,
            socketConnectStore: getIt<SocketConnectStore>(),
            subscribeSocket: getIt<SubscribeSocket>(),
          ),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Socket 聊天'),
          actions: <Widget>[
            IconButton(
              tooltip: '前往 Socket 配置',
              onPressed: () => context.push(socketConfigRoutePath),
              icon: const Icon(Icons.settings_input_component_outlined),
            ),
          ],
        ),
        body: BlocBuilder<SocketChatBloc, SocketChatPageState>(
          builder: (BuildContext context, SocketChatPageState state) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _scrollToBottom();
            });

            return Column(
              children: <Widget>[
                _buildStatusBar(context, state),
                Expanded(
                  child: Stack(
                    children: <Widget>[
                      Container(
                        color: const Color(0xFFF6F7FB),
                        child:
                            state.messages.isEmpty
                                ? _buildEmptyState(context)
                                : ListView.separated(
                                  controller: _messageScrollController,
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    16,
                                    16,
                                    24,
                                  ),
                                  itemCount: state.messages.length,
                                  separatorBuilder:
                                      (_, __) => const SizedBox(height: 12),
                                  itemBuilder: (context, index) {
                                    final SocketChatItem item =
                                        state.messages[index];
                                    return _buildMessageBubble(item);
                                  },
                                ),
                      ),
                      if (_isLogPanelVisible || _isAckMockPanelVisible)
                        Positioned.fill(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(12),
                            child: Align(
                              alignment: Alignment.topCenter,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 720,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    if (_isLogPanelVisible)
                                      _buildLogPanel(context, state),
                                    if (_isLogPanelVisible &&
                                        _isAckMockPanelVisible)
                                      const SizedBox(height: 12),
                                    if (_isAckMockPanelVisible)
                                      _buildMockAckPanel(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                _buildComposer(context, state),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildStatusBar(BuildContext context, SocketChatPageState state) {
    final String currentToken = state.currentToken ?? '-';
    final int offlineDeliveryCount = state.offlineDeliveryCount;
    final bool hasMockAckConfig =
        _serverDelayController.text.trim().isNotEmpty ||
        _receiverDelayController.text.trim().isNotEmpty ||
        _dropServerAckCountController.text.trim().isNotEmpty ||
        _dropReceiverAckCountController.text.trim().isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Chip(
            avatar: Icon(
              state.isConnected ? Icons.link : Icons.link_off,
              size: 18,
            ),
            label: Text(state.isConnected ? '已连接' : '未连接'),
          ),
          Chip(
            avatar: Icon(
              state.isAuthenticated
                  ? Icons.verified_user
                  : Icons.person_off_outlined,
              size: 18,
            ),
            label: Text(state.isAuthenticated ? '鉴权通过' : '未鉴权'),
          ),
          Chip(label: Text('Room: ${state.currentRoomId}')),
          Chip(label: Text('Token: $currentToken')),
          Chip(label: Text('Topic: ${state.currentTopic}')),
          FilledButton.tonalIcon(
            onPressed: () {
              setState(() {
                _isLogPanelVisible = !_isLogPanelVisible;
              });
            },
            icon: Icon(
              _isLogPanelVisible ? Icons.article : Icons.article_outlined,
            ),
            label: Text(
              state.logs.isNotEmpty ? '日志(${state.logs.length})' : '日志',
            ),
          ),
          FilledButton.tonalIcon(
            onPressed: () {
              setState(() {
                _isAckMockPanelVisible = !_isAckMockPanelVisible;
              });
            },
            icon: Icon(
              _isAckMockPanelVisible ? Icons.tune : Icons.tune_outlined,
            ),
            label: Text(hasMockAckConfig ? 'ACK Mock[已配]' : 'ACK Mock'),
          ),
          if (offlineDeliveryCount > 0)
            Chip(
              avatar: const Icon(Icons.inventory_2_outlined, size: 18),
              label: Text('离线补发: $offlineDeliveryCount'),
            ),
          if (!state.isAuthenticated)
            FilledButton.tonalIcon(
              onPressed: () => context.push(socketConfigRoutePath),
              icon: const Icon(Icons.settings),
              label: const Text('去 Socket 配置页'),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.chat_bubble_outline,
              size: 56,
              color: Colors.indigo.shade300,
            ),
            const SizedBox(height: 12),
            const Text(
              '还没有聊天消息',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              '请先去 Socket 配置页配置 token 并建立连接，之后这里只负责聊天展示和发送。',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: () => context.push(socketConfigRoutePath),
              child: const Text('打开 Socket 配置页'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogPanel(BuildContext context, SocketChatPageState state) {
    final bool hasLogs = state.logs.isNotEmpty;
    return Material(
      color: Colors.transparent,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.article_outlined, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'Socket 日志${hasLogs ? ' (${state.logs.length})' : ''}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  if (hasLogs)
                    TextButton(
                      onPressed:
                          () => context.read<SocketChatBloc>().clearLogs(),
                      child: const Text('清空'),
                    ),
                  IconButton(
                    tooltip: '关闭日志面板',
                    onPressed: () {
                      setState(() {
                        _isLogPanelVisible = false;
                      });
                    },
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxHeight: 160),
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child:
                  hasLogs
                      ? DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0xFF111827),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ListView.separated(
                          reverse: true,
                          padding: const EdgeInsets.all(10),
                          shrinkWrap: true,
                          itemCount: state.logs.length,
                          separatorBuilder:
                              (_, __) => const SizedBox(height: 6),
                          itemBuilder: (context, index) {
                            final String line =
                                state.logs[state.logs.length - 1 - index];
                            return Text(
                              line,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                height: 1.35,
                              ),
                            );
                          },
                        ),
                      )
                      : Container(
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF7F8FA),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          '暂无日志输出',
                          style: TextStyle(color: Colors.black54),
                        ),
                      ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(SocketChatItem item) {
    final bool isSystem = item.isSystem;
    final bool isMine = item.isMine;

    if (isSystem) {
      return Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color:
                item.isOfflineDelivery
                    ? Colors.orange.shade100
                    : Colors.amber.shade100,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (item.isOfflineDelivery) ...<Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade200,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    '离线补发',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: Colors.deepOrange,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  item.content,
                  style: const TextStyle(color: Colors.black87),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Column(
          crossAxisAlignment:
              isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Flexible(
                    child: Text(
                      '${item.sender} -> ${item.receiver}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.black54,
                      ),
                    ),
                  ),
                  if (item.isOfflineDelivery) ...<Widget>[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade100,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        '离线消息',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: Colors.orange,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: isMine ? Colors.indigo.shade400 : Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                item.content,
                style: TextStyle(
                  color: isMine ? Colors.white : Colors.black87,
                  height: 1.4,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 4, right: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    _formatTime(item.createdAt),
                    style: const TextStyle(fontSize: 11, color: Colors.black45),
                  ),
                  if (isMine && item.deliveryStatus != null) ...<Widget>[
                    const SizedBox(width: 8),
                    Text(
                      item.deliveryStatus!.label,
                      style: TextStyle(
                        fontSize: 11,
                        color: _deliveryStatusColor(item.deliveryStatus!),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComposer(BuildContext context, SocketChatPageState state) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                _buildComposerAction(
                  icon: Icons.video_call_outlined,
                  tooltip: '视频通话',
                  enabled: state.isAuthenticated,
                  onTap: () {
                    final String currentPath =
                        appRouter.routeInformationProvider.value.uri.path;
                    if (currentPath == rtcVideoCallRoutePath) {
                      return;
                    }
                    context.push(
                      rtcVideoCallLocation(roomId: state.currentRoomId),
                    );
                  },
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendCurrentMessage(context),
                    decoration: InputDecoration(
                      hintText:
                          state.isAuthenticated
                              ? '输入聊天内容...'
                              : '请先去 Socket 配置页配置 token 并连接',
                      filled: true,
                      fillColor: const Color(0xFFF2F3F5),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide(color: Colors.green.shade300),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed:
                      state.isAuthenticated
                          ? () => _sendCurrentMessage(context)
                          : null,
                  style: FilledButton.styleFrom(
                    shape: const CircleBorder(),
                    padding: const EdgeInsets.all(16),
                  ),
                  child: const Icon(Icons.send),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMockAckPanel() {
    return Material(
      color: Colors.transparent,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.tune, size: 18),
                  const SizedBox(width: 8),
                  const Text(
                    'ACK Mock 参数',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _clearAckMockInputs,
                    child: const Text('清空'),
                  ),
                  IconButton(
                    tooltip: '关闭 ACK Mock 面板',
                    onPressed: () {
                      setState(() {
                        _isAckMockPanelVisible = false;
                      });
                    },
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 0, 12, 0),
              child: Text(
                '直接在聊天窗口输入延迟/丢 ACK 次数，不填则按正常流程发送',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final _AckMockPreset preset in _ackMockPresets)
                    ActionChip(
                      label: Text(preset.label),
                      onPressed: () => _applyAckMockPreset(preset),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  _buildMockAckField(
                    controller: _serverDelayController,
                    label: 'serverDelayMs',
                  ),
                  _buildMockAckField(
                    controller: _receiverDelayController,
                    label: 'receiverDelayMs',
                  ),
                  _buildMockAckField(
                    controller: _dropServerAckCountController,
                    label: 'dropServerAckCount',
                  ),
                  _buildMockAckField(
                    controller: _dropReceiverAckCountController,
                    label: 'dropReceiverAckCount',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMockAckField({
    required TextEditingController controller,
    required String label,
  }) {
    return SizedBox(
      width: 150,
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  void _sendCurrentMessage(BuildContext context) {
    final String text = _messageController.text.trim();
    if (text.isEmpty) {
      return;
    }

    final Map<String, dynamic>? mockAck = _buildMockAckPayload(context);
    if (mockAck == null) {
      return;
    }

    context.read<SocketChatBloc>().sendChatMessage(text, mockAck: mockAck);
    _messageController.clear();
  }

  Map<String, dynamic>? _buildMockAckPayload(BuildContext context) {
    final Map<String, dynamic> mockAck = <String, dynamic>{};

    final int? serverDelayMs = _parseNonNegativeInt(
      context,
      controller: _serverDelayController,
      fieldName: 'serverDelayMs',
    );
    if (serverDelayMs == null &&
        _serverDelayController.text.trim().isNotEmpty) {
      return null;
    }
    if (serverDelayMs != null) {
      mockAck['serverDelayMs'] = serverDelayMs;
    }

    final int? receiverDelayMs = _parseNonNegativeInt(
      context,
      controller: _receiverDelayController,
      fieldName: 'receiverDelayMs',
    );
    if (receiverDelayMs == null &&
        _receiverDelayController.text.trim().isNotEmpty) {
      return null;
    }
    if (receiverDelayMs != null) {
      mockAck['receiverDelayMs'] = receiverDelayMs;
    }

    final int? dropServerAckCount = _parseNonNegativeInt(
      context,
      controller: _dropServerAckCountController,
      fieldName: 'dropServerAckCount',
    );
    if (dropServerAckCount == null &&
        _dropServerAckCountController.text.trim().isNotEmpty) {
      return null;
    }
    if (dropServerAckCount != null) {
      mockAck['dropServerAckCount'] = dropServerAckCount;
    }

    final int? dropReceiverAckCount = _parseNonNegativeInt(
      context,
      controller: _dropReceiverAckCountController,
      fieldName: 'dropReceiverAckCount',
    );
    if (dropReceiverAckCount == null &&
        _dropReceiverAckCountController.text.trim().isNotEmpty) {
      return null;
    }
    if (dropReceiverAckCount != null) {
      mockAck['dropReceiverAckCount'] = dropReceiverAckCount;
    }

    // 全部留空表示不启用 ACK Mock，此时应按普通消息正常发送。
    return mockAck;
  }

  int? _parseNonNegativeInt(
    BuildContext context, {
    required TextEditingController controller,
    required String fieldName,
  }) {
    final String raw = controller.text.trim();
    if (raw.isEmpty) {
      return null;
    }

    final int? value = int.tryParse(raw);
    if (value == null || value < 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$fieldName 必须是大于等于 0 的整数')));
      return null;
    }
    return value;
  }

  void _applyAckMockPreset(_AckMockPreset preset) {
    _serverDelayController.text = preset.serverDelayMs?.toString() ?? '';
    _receiverDelayController.text = preset.receiverDelayMs?.toString() ?? '';
    _dropServerAckCountController.text =
        preset.dropServerAckCount?.toString() ?? '';
    _dropReceiverAckCountController.text =
        preset.dropReceiverAckCount?.toString() ?? '';
    setState(() {});
  }

  void _clearAckMockInputs() {
    _serverDelayController.clear();
    _receiverDelayController.clear();
    _dropServerAckCountController.clear();
    _dropReceiverAckCountController.clear();
    setState(() {});
  }

  Widget _buildComposerAction({
    required IconData icon,
    required String tooltip,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: enabled ? onTap : null,
        child: Ink(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: enabled ? const Color(0xFFF2F3F5) : const Color(0xFFE5E7EB),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Icon(
            icon,
            color: enabled ? Colors.black87 : Colors.black26,
            size: 22,
          ),
        ),
      ),
    );
  }

  void _scrollToBottom() {
    if (!_messageScrollController.hasClients) {
      return;
    }

    _messageScrollController.animateTo(
      _messageScrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  String _formatTime(DateTime time) {
    String twoDigits(int value) => value < 10 ? '0$value' : '$value';
    return '${twoDigits(time.hour)}:${twoDigits(time.minute)}:${twoDigits(time.second)}';
  }

  Color _deliveryStatusColor(SocketChatDeliveryStatus status) {
    switch (status) {
      case SocketChatDeliveryStatus.sending:
        return Colors.black45;
      case SocketChatDeliveryStatus.serverReceived:
        return Colors.blueGrey;
      case SocketChatDeliveryStatus.receiverReceived:
        return Colors.green;
      case SocketChatDeliveryStatus.failed:
        return Colors.red;
    }
  }
}
