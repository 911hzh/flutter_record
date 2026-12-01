import 'dart:async';

import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:injectable/injectable.dart';
import 'package:flutter_socket_webrtc/base/cutil/StoreBase.dart';
import 'package:flutter_socket_webrtc/base/model/socket/RTCVideoCallEnvelope.dart';
import 'package:flutter_socket_webrtc/base/model/socket/RTCVideoCallModels.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketConnectState.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketChatModels.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketData.dart';
import 'package:flutter_socket_webrtc/base/socket/SocketTopics.dart';
import 'package:flutter_socket_webrtc/base/store/MeStore.dart';
import 'package:flutter_socket_webrtc/base/store/SocketConnectStore.dart';
import 'package:flutter_socket_webrtc/base/store/SubscribeSocket.dart';

class RTCVideoCallSessionState {
  const RTCVideoCallSessionState({
    required this.phase,
    required this.roomId,
    required this.peerToken,
    required this.sessionId,
    required this.statusMessage,
    required this.microphoneEnabled,
    required this.cameraEnabled,
    required this.logs,
  });

  const RTCVideoCallSessionState.initial()
    : phase = RTCVideoCallPhase.idle,
      roomId = null,
      peerToken = null,
      sessionId = null,
      statusMessage = '等待发起视频通话',
      microphoneEnabled = true,
      cameraEnabled = true,
      logs = const <String>[];

  final RTCVideoCallPhase phase;
  final String? roomId;
  final String? peerToken;
  final String? sessionId;
  final String statusMessage;
  final bool microphoneEnabled;
  final bool cameraEnabled;
  final List<String> logs;

  bool get isInCallFlow =>
      phase == RTCVideoCallPhase.outgoing ||
      phase == RTCVideoCallPhase.incoming ||
      phase == RTCVideoCallPhase.connecting ||
      phase == RTCVideoCallPhase.connected;

  RTCVideoCallSessionState copyWith({
    RTCVideoCallPhase? phase,
    String? roomId,
    bool clearRoomId = false,
    String? peerToken,
    bool clearPeerToken = false,
    String? sessionId,
    bool clearSessionId = false,
    String? statusMessage,
    bool? microphoneEnabled,
    bool? cameraEnabled,
    List<String>? logs,
  }) {
    return RTCVideoCallSessionState(
      phase: phase ?? this.phase,
      roomId: clearRoomId ? null : (roomId ?? this.roomId),
      peerToken: clearPeerToken ? null : (peerToken ?? this.peerToken),
      sessionId: clearSessionId ? null : (sessionId ?? this.sessionId),
      statusMessage: statusMessage ?? this.statusMessage,
      microphoneEnabled: microphoneEnabled ?? this.microphoneEnabled,
      cameraEnabled: cameraEnabled ?? this.cameraEnabled,
      logs: logs ?? this.logs,
    );
  }
}

@singleton
class RTCVideoCallSessionStore extends StoreBase<RTCVideoCallSessionState> {
  RTCVideoCallSessionStore({
    required SocketConnectStore socketConnectStore,
    required SubscribeSocket subscribeSocket,
    required MeStore meStore,
  }) : _socketConnectStore = socketConnectStore,
       _meStore = meStore,
       super(const RTCVideoCallSessionState.initial()) {
    _socketSubscription = _socketConnectStore.stream.listen(_handleConnectionChanged);
    _eventSubscription = subscribeSocket.rtcVideoCallMessages.listen(_handleSocketMessage);
    _handleConnectionChanged(_socketConnectStore.state);
  }

  final SocketConnectStore _socketConnectStore;
  final MeStore _meStore;
  final RTCVideoRenderer localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer remoteRenderer = RTCVideoRenderer();

  StreamSubscription<SocketConnectState>? _socketSubscription;
  StreamSubscription<SocketData>? _eventSubscription;
  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  bool _renderersReady = false;
  String _preferredRoomId = defaultChatRoomId;
  int _outboundMessageSeed = 0;

  @override
  Future<RTCVideoCallSessionState> get() async {
    return state;
  }

  /// 初始化渲染器，确保在页面首次订阅前资源已可用。
  Future<void> start() async {
    await _ensureRenderersReady();
  }

  void bindRoomId(String roomId) {
    final String normalizedRoomId = roomId.trim();
    _preferredRoomId = normalizedRoomId.isEmpty ? defaultChatRoomId : normalizedRoomId;
  }

  /// [主叫-发起] 发送视频通话邀请。
  ///
  /// 这里不会立即创建 `PeerConnection`，而是先发出 `callInvite`。
  /// 执行完成后，下一步需要等待对端返回：
  /// - `callAccept`：继续由主叫创建 Offer
  /// - `callReject` / `callBusy` / `callTimeout`：结束本轮呼叫
  Future<void> startOutgoingCall({required String roomId}) async {
    if (!_socketConnectStore.state.isAuthenticated) {
      _setStatus(RTCVideoCallPhase.failed, '请先完成 Socket 连接后再发起视频通话');
      return;
    }

    final String selfToken = _currentToken;
    final String targetRoomId = roomId.trim().isEmpty ? _preferredRoomId : roomId.trim();
    if (selfToken.isEmpty) {
      _setStatus(RTCVideoCallPhase.failed, '当前账号状态异常，无法发起视频通话');
      return;
    }
    if (targetRoomId.isEmpty) {
      _setStatus(RTCVideoCallPhase.failed, '当前 roomId 为空，无法发起视频通话');
      return;
    }
    if (_hasActiveCallRoom) {
      _appendLog('Call', '当前已有 room ${state.roomId} 的通话流程进行中');
      return;
    }

    await _ensureRenderersReady();
    emit(
      state.copyWith(
        phase: RTCVideoCallPhase.outgoing,
        roomId: targetRoomId,
        clearPeerToken: true,
        statusMessage: '正在呼叫 room $targetRoomId 中的联系人...',
      ),
    );
    _dispatch(RTCVideoCallMessageType.callInvite, <String, dynamic>{'roomId': targetRoomId, 'mediaType': 'video'});
    _appendLog('Call', '向 room $targetRoomId 发起视频通话');
  }

  /// [被叫-本地操作] 接听来电并回发 `callAccept`。
  ///
  /// 执行完成后，下一步等待主叫发来 `webrtcOffer`，
  /// 再由被叫生成 `webrtcAnswer` 返回。
  Future<void> acceptIncomingCall() async {
    if (state.phase != RTCVideoCallPhase.incoming || state.sessionId == null) {
      return;
    }
    await _ensureRenderersReady();
    await _ensureLocalMedia();
    await _ensurePeerConnection();
    emit(state.copyWith(phase: RTCVideoCallPhase.connecting, statusMessage: '正在建立连接...'));
    _dispatch(RTCVideoCallMessageType.callAccept, <String, dynamic>{'sessionId': state.sessionId});
    _appendLog('Call', '已接听来电，等待对端 offer');
  }

  /// [被叫-本地操作] 拒绝来电并回发 `callReject`。
  ///
  /// 执行完成后，本轮来电直接结束，不再等待后续信令。
  Future<void> rejectIncomingCall() async {
    if (state.sessionId == null) {
      return;
    }
    _dispatch(RTCVideoCallMessageType.callReject, <String, dynamic>{'sessionId': state.sessionId});
    _appendLog('Call', '已拒绝来电');
    await _resetCallState(RTCVideoCallPhase.rejected, '已拒绝来电', keepPeerToken: true);
  }

  /// [主叫-本地操作] 取消尚未接通的外呼，并回发 `callCancel`。
  ///
  /// 执行完成后，本轮外呼直接结束，不再等待后续信令。
  Future<void> cancelOutgoingCall() async {
    if (state.sessionId != null) {
      _dispatch(RTCVideoCallMessageType.callCancel, <String, dynamic>{'sessionId': state.sessionId});
    }
    _appendLog('Call', '已取消呼叫');
    await _resetToReadyState();
  }

  /// [通用-本地操作] 主动挂断当前会话，并回发 `callHangup`。
  ///
  /// 执行完成后，本轮会话结束，不再等待后续信令。
  Future<void> hangup() async {
    if (state.sessionId != null) {
      _dispatch(RTCVideoCallMessageType.callHangup, <String, dynamic>{'sessionId': state.sessionId});
    }
    _appendLog('Call', '已挂断通话');
    await _resetCallState(RTCVideoCallPhase.ended, '通话已结束', keepPeerToken: true);
  }

  /// 页面关闭或返回时统一清理当前会话，避免单例 store 保留旧状态。
  Future<void> leavePage() async {
    switch (state.phase) {
      case RTCVideoCallPhase.outgoing:
        if (state.sessionId != null) {
          _dispatch(RTCVideoCallMessageType.callCancel, <String, dynamic>{'sessionId': state.sessionId});
        }
        _appendLog('Call', '离开页面，已取消当前呼叫');
        break;
      case RTCVideoCallPhase.incoming:
        if (state.sessionId != null) {
          _dispatch(RTCVideoCallMessageType.callReject, <String, dynamic>{'sessionId': state.sessionId});
        }
        _appendLog('Call', '离开页面，已拒绝当前来电');
        break;
      case RTCVideoCallPhase.connecting:
      case RTCVideoCallPhase.connected:
        if (state.sessionId != null) {
          _dispatch(RTCVideoCallMessageType.callHangup, <String, dynamic>{'sessionId': state.sessionId});
        }
        _appendLog('Call', '离开页面，已挂断当前通话');
        break;
      case RTCVideoCallPhase.idle:
      case RTCVideoCallPhase.ended:
      case RTCVideoCallPhase.rejected:
      case RTCVideoCallPhase.busy:
      case RTCVideoCallPhase.timeout:
      case RTCVideoCallPhase.failed:
        break;
    }

    await _resetToReadyState();
  }

  /// 切换本地音频轨状态。
  Future<void> toggleMicrophone() async {
    final MediaStream? stream = _localStream;
    if (stream == null) {
      return;
    }

    final bool nextEnabled = !state.microphoneEnabled;
    for (final MediaStreamTrack track in stream.getAudioTracks()) {
      track.enabled = nextEnabled;
    }
    emit(state.copyWith(microphoneEnabled: nextEnabled));
  }

  /// 切换本地视频轨状态。
  Future<void> toggleCamera() async {
    final MediaStream? stream = _localStream;
    if (stream == null) {
      return;
    }

    final bool nextEnabled = !state.cameraEnabled;
    for (final MediaStreamTrack track in stream.getVideoTracks()) {
      track.enabled = nextEnabled;
    }
    emit(state.copyWith(cameraEnabled: nextEnabled));
  }

  /// 在前后摄像头之间切换。
  Future<void> switchCamera() async {
    final MediaStream? stream = _localStream;
    if (stream == null || stream.getVideoTracks().isEmpty) {
      return;
    }

    await Helper.switchCamera(stream.getVideoTracks().first, null, stream);
  }

  /// 清空当前 store 维护的调试日志。
  void clearLogs() {
    emit(state.copyWith(logs: const <String>[]));
  }

  /// 把底层连接状态同步到 RTC store。
  ///
  /// 如果连接中断且当前正在通话流程中，直接结束通话。
  void _handleConnectionChanged(SocketConnectState snapshot) {
    if (!snapshot.isConnected && state.isInCallFlow) {
      unawaited(_resetCallState(RTCVideoCallPhase.ended, 'Socket 已断开，通话结束', keepPeerToken: true));
    }
  }

  /// [公共-接收入口] 统一处理 `/webrtc` topic 下的所有信令消息。
  ///
  /// 这里会把接收到的信令按职责拆成三类：
  /// - 主叫处理：主叫在外呼后等待的回包
  /// - 被叫处理：被叫收到的来电邀请与 Offer
  /// - 公共处理：双方都会遇到的结束态、状态同步和 ICE
  Future<void> _handleSocketMessage(SocketData socketMessage) async {
    final RTCVideoCallEnvelope envelope = RTCVideoCallEnvelope.fromJson(_normalizeIncomingMessage(socketMessage));
    switch (envelope.type) {
      case RTCVideoCallMessageType.callAccept:
      case RTCVideoCallMessageType.webrtcAnswer:
        await _handleCallerSignal(envelope);
        break;
      case RTCVideoCallMessageType.callInvite:
      case RTCVideoCallMessageType.webrtcOffer:
        await _handleCalleeSignal(envelope);
        break;
      case RTCVideoCallMessageType.callReject:
      case RTCVideoCallMessageType.callCancel:
      case RTCVideoCallMessageType.callHangup:
      case RTCVideoCallMessageType.callBusy:
      case RTCVideoCallMessageType.callTimeout:
      case RTCVideoCallMessageType.callState:
      case RTCVideoCallMessageType.webrtcIceCandidate:
        await _handleSharedSignal(envelope);
        break;
    }
  }

  /// [主叫-接收] 处理主叫在外呼流程里等待的回包信令。
  ///
  /// - `callAccept`：对端已接听，下一步由主叫创建 `webrtcOffer`
  /// - `webrtcAnswer`：对端已返回 Answer，下一步等待 ICE 与媒体连通
  Future<void> _handleCallerSignal(RTCVideoCallEnvelope envelope) async {
    switch (envelope.type) {
      case RTCVideoCallMessageType.callAccept:
        await _onCallerAcceptedByPeer(envelope);
        break;
      case RTCVideoCallMessageType.webrtcAnswer:
        await _onCallerReceivedAnswer(envelope);
        break;
      default:
        break;
    }
  }

  /// [被叫-接收] 处理被叫在来电流程里收到的信令。
  ///
  /// - `callInvite`：收到主叫邀请，下一步等待用户接听或拒绝
  /// - `webrtcOffer`：主叫已发送 Offer，下一步由被叫生成 `webrtcAnswer`
  Future<void> _handleCalleeSignal(RTCVideoCallEnvelope envelope) async {
    switch (envelope.type) {
      case RTCVideoCallMessageType.callInvite:
        await _onCalleeReceivedInvite(envelope);
        break;
      case RTCVideoCallMessageType.webrtcOffer:
        await _onCalleeReceivedOffer(envelope);
        break;
      default:
        break;
    }
  }

  /// [公共-接收] 处理双方都会遇到的结束态、状态同步和 ICE 信令。
  ///
  /// 执行完成后：
  /// - 结束态信令会直接结束或重置当前流程
  /// - `callState` 会更新当前会话元数据
  /// - `webrtcIceCandidate` 会继续等待更多 candidate 或媒体连通
  Future<void> _handleSharedSignal(RTCVideoCallEnvelope envelope) async {
    switch (envelope.type) {
      case RTCVideoCallMessageType.callReject:
        await _resetCallState(RTCVideoCallPhase.rejected, envelope.message ?? '对方已拒绝');
        break;
      case RTCVideoCallMessageType.callCancel:
        await _resetCallState(RTCVideoCallPhase.ended, envelope.message ?? '对方已取消通话');
        break;
      case RTCVideoCallMessageType.callHangup:
        await _resetCallState(RTCVideoCallPhase.ended, envelope.message ?? '对方已挂断');
        break;
      case RTCVideoCallMessageType.callBusy:
        await _resetCallState(RTCVideoCallPhase.busy, envelope.message ?? '对方忙线中');
        break;
      case RTCVideoCallMessageType.callTimeout:
        await _resetCallState(RTCVideoCallPhase.timeout, envelope.message ?? '对方当前无法接听');
        break;
      case RTCVideoCallMessageType.callState:
        emit(
          state.copyWith(
            sessionId: envelope.sessionId ?? state.sessionId,
            roomId: envelope.roomId ?? state.roomId,
            peerToken: envelope.to == _currentToken ? envelope.from : envelope.to ?? state.peerToken,
            statusMessage: envelope.message ?? state.statusMessage,
          ),
        );
        _appendLog('Call', envelope.message ?? '呼叫状态已更新');
        break;
      case RTCVideoCallMessageType.webrtcIceCandidate:
        await _onRemoteIceCandidate(envelope);
        break;
      default:
        break;
    }
  }

  /// [被叫-接收] 收到主叫发来的 `callInvite`。
  ///
  /// 如果当前已有其他房间通话流程，会直接回 `callBusy`。
  /// 否则进入 `incoming` 状态，下一步等待用户显式调用：
  /// - `acceptIncomingCall()`
  /// - `rejectIncomingCall()`
  Future<void> _onCalleeReceivedInvite(RTCVideoCallEnvelope envelope) async {
    if (_hasActiveCallRoom) {
      _dispatch(RTCVideoCallMessageType.callBusy, <String, dynamic>{
        'sessionId': envelope.sessionId,
        'roomId': envelope.roomId ?? state.roomId,
        'to': envelope.from,
        'message': '当前 room ${state.roomId} 已有通话进行中',
      });
      _appendLog('Call', '收到来自 ${envelope.from ?? 'unknown'} 的来电，但当前 room ${state.roomId} 已在通话中');
      return;
    }

    await _ensureRenderersReady();
    emit(
      state.copyWith(
        phase: RTCVideoCallPhase.incoming,
        sessionId: envelope.sessionId,
        roomId: envelope.roomId,
        peerToken: envelope.from,
        statusMessage: envelope.message ?? '收到视频来电',
      ),
    );
    _appendLog('Call', envelope.message ?? '收到视频来电');
  }

  /// [主叫-接收] 收到对端 `callAccept`，开始创建 Offer。
  ///
  /// 执行完成后，下一步会立即发送 `webrtcOffer`，
  /// 然后继续等待对端返回 `webrtcAnswer`。
  Future<void> _onCallerAcceptedByPeer(RTCVideoCallEnvelope envelope) async {
    await _ensureRenderersReady();
    await _ensureLocalMedia();
    await _ensurePeerConnection();
    emit(
      state.copyWith(
        phase: RTCVideoCallPhase.connecting,
        sessionId: envelope.sessionId ?? state.sessionId,
        roomId: envelope.roomId ?? state.roomId,
        peerToken: envelope.from == _currentToken ? envelope.to : envelope.from,
        statusMessage: envelope.message ?? '对方已接听，正在建立连接...',
      ),
    );
    _appendLog('Call', envelope.message ?? '对方已接听，开始创建 offer');
    await _createAndSendOffer();
  }

  /// [被叫-接收] 收到主叫发来的 `webrtcOffer`，生成并回发 `webrtcAnswer`。
  ///
  /// 执行完成后，下一步等待 ICE candidate 持续补齐，并等待媒体真正连通。
  Future<void> _onCalleeReceivedOffer(RTCVideoCallEnvelope envelope) async {
    await _ensureRenderersReady();
    await _ensureLocalMedia();
    await _ensurePeerConnection();
    if (envelope.sdp == null) {
      return;
    }

    await _peerConnection!.setRemoteDescription(RTCSessionDescription(envelope.sdp!, 'offer'));
    final RTCSessionDescription answer = await _peerConnection!.createAnswer();
    await _peerConnection!.setLocalDescription(answer);
    _dispatch(RTCVideoCallMessageType.webrtcAnswer, <String, dynamic>{
      'sessionId': envelope.sessionId ?? state.sessionId,
      'to': envelope.from,
      'sdp': answer.sdp,
    });
    emit(
      state.copyWith(
        phase: RTCVideoCallPhase.connecting,
        sessionId: envelope.sessionId ?? state.sessionId,
        roomId: envelope.roomId ?? state.roomId,
        peerToken: envelope.from,
        statusMessage: '已发送 answer，等待媒体连通',
      ),
    );
    _appendLog('WebRTC', '已处理远端 offer 并返回 answer');
  }

  /// [主叫-接收] 收到被叫回发的 `webrtcAnswer`，完成 SDP 协商。
  ///
  /// 执行完成后，下一步等待 ICE candidate 与 `PeerConnection`
  /// 状态回调把会话推进到 `connected`。
  Future<void> _onCallerReceivedAnswer(RTCVideoCallEnvelope envelope) async {
    if (_peerConnection == null || envelope.sdp == null) {
      return;
    }

    await _peerConnection!.setRemoteDescription(RTCSessionDescription(envelope.sdp!, 'answer'));
    emit(state.copyWith(phase: RTCVideoCallPhase.connected, statusMessage: '视频通话已建立'));
    _appendLog('WebRTC', '已应用远端 answer');
  }

  /// [公共-接收] 把远端发来的 `webrtcIceCandidate` 添加到当前连接。
  ///
  /// 执行完成后，下一步继续等待更多 candidate，
  /// 或等待 `PeerConnection` 状态进入 `connected`。
  Future<void> _onRemoteIceCandidate(RTCVideoCallEnvelope envelope) async {
    if (_peerConnection == null || envelope.candidate == null) {
      return;
    }

    await _peerConnection!.addCandidate(RTCIceCandidate(envelope.candidate, envelope.sdpMid, envelope.sdpMLineIndex));
  }

  /// [主叫-发送] 创建本地 Offer 并通过信令通道发送给对端。
  ///
  /// 执行完成后，下一步等待对端返回 `webrtcAnswer`。
  Future<void> _createAndSendOffer() async {
    final RTCPeerConnection? peerConnection = _peerConnection;
    if (peerConnection == null) {
      return;
    }

    final RTCSessionDescription offer = await peerConnection.createOffer();
    await peerConnection.setLocalDescription(offer);
    _dispatch(RTCVideoCallMessageType.webrtcOffer, <String, dynamic>{
      'sessionId': state.sessionId,
      'to': state.peerToken,
      'sdp': offer.sdp,
    });
  }

  /// 初始化本地与远端视频渲染器。
  Future<void> _ensureRenderersReady() async {
    if (_renderersReady) {
      return;
    }
    await localRenderer.initialize();
    await remoteRenderer.initialize();
    _renderersReady = true;
  }

  /// 首次接入媒体时申请摄像头和麦克风权限，并绑定本地预览。
  Future<void> _ensureLocalMedia() async {
    if (_localStream != null) {
      return;
    }

    final MediaStream stream = await navigator.mediaDevices.getUserMedia(<String, dynamic>{
      'audio': true,
      'video': <String, dynamic>{
        'facingMode': 'user',
        'width': <String, dynamic>{'ideal': 1280},
        'height': <String, dynamic>{'ideal': 720},
      },
    });
    _localStream = stream;
    localRenderer.srcObject = stream;
    emit(state.copyWith(microphoneEnabled: true, cameraEnabled: true));
  }

  /// 懒加载创建 `RTCPeerConnection` 并绑定轨道与回调。
  Future<void> _ensurePeerConnection() async {
    if (_peerConnection != null) {
      return;
    }

    final RTCPeerConnection peerConnection = await createPeerConnection(<String, dynamic>{
      'iceServers': <Map<String, dynamic>>[
        <String, dynamic>{'urls': 'stun:stun.l.google.com:19302'},
      ],
    });

    _peerConnection = peerConnection;

    final MediaStream? stream = _localStream;
    if (stream != null) {
      for (final MediaStreamTrack track in stream.getTracks()) {
        await peerConnection.addTrack(track, stream);
      }
    }

    peerConnection.onIceCandidate = (RTCIceCandidate candidate) {
      if (candidate.candidate == null || candidate.candidate!.isEmpty) {
        return;
      }
      _dispatch(RTCVideoCallMessageType.webrtcIceCandidate, <String, dynamic>{
        'sessionId': state.sessionId,
        'to': state.peerToken,
        'candidate': candidate.candidate,
        'sdpMid': candidate.sdpMid,
        'sdpMLineIndex': candidate.sdpMLineIndex,
      });
    };

    peerConnection.onTrack = (RTCTrackEvent event) {
      if (event.streams.isEmpty) {
        return;
      }
      remoteRenderer.srcObject = event.streams.first;
      emit(state.copyWith(phase: RTCVideoCallPhase.connected, statusMessage: '视频通话已建立'));
    };

    peerConnection.onConnectionState = (RTCPeerConnectionState connectionState) {
      switch (connectionState) {
        case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
          emit(state.copyWith(phase: RTCVideoCallPhase.connected, statusMessage: '视频通话已建立'));
          break;
        case RTCPeerConnectionState.RTCPeerConnectionStateConnecting:
          emit(state.copyWith(phase: RTCVideoCallPhase.connecting, statusMessage: '正在建立媒体连接...'));
          break;
        case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
        case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
        case RTCPeerConnectionState.RTCPeerConnectionStateClosed:
          unawaited(_resetCallState(RTCVideoCallPhase.ended, '媒体连接已断开', keepPeerToken: true));
          break;
        default:
          break;
      }
    };
  }

  /// 关闭并释放当前 `PeerConnection`。
  Future<void> _disposePeerConnection() async {
    final RTCPeerConnection? peerConnection = _peerConnection;
    _peerConnection = null;
    await peerConnection?.close();
  }

  /// 关闭本地媒体流，并清理预览与远端渲染绑定。
  Future<void> _disposeLocalMedia() async {
    final MediaStream? stream = _localStream;
    _localStream = null;
    localRenderer.srcObject = null;
    remoteRenderer.srcObject = null;
    if (stream != null) {
      for (final MediaStreamTrack track in stream.getTracks()) {
        await track.stop();
      }
      await stream.dispose();
    }
  }

  /// 结束当前通话流程，并把状态重置到指定阶段。
  Future<void> _resetCallState(RTCVideoCallPhase phase, String message, {bool keepPeerToken = false}) async {
    await _disposePeerConnection();
    await _disposeLocalMedia();
    emit(
      state.copyWith(
        phase: phase,
        statusMessage: message,
        microphoneEnabled: true,
        cameraEnabled: true,
        clearRoomId: true,
        clearSessionId: true,
        peerToken: keepPeerToken ? state.peerToken : null,
        clearPeerToken: !keepPeerToken,
      ),
    );
    _appendLog('Call', message);
  }

  /// 回到“可再次发起通话”的初始就绪状态。
  Future<void> _resetToReadyState() async {
    await _disposePeerConnection();
    await _disposeLocalMedia();
    emit(
      state.copyWith(
        phase: RTCVideoCallPhase.idle,
        statusMessage: '点击下方按钮发起视频通话',
        microphoneEnabled: true,
        cameraEnabled: true,
        clearRoomId: true,
        clearSessionId: true,
        clearPeerToken: true,
      ),
    );
  }

  /// 统一通过 `SocketConnectStore` 发送 RTC 信令。
  void _dispatch(RTCVideoCallMessageType type, Map<String, dynamic> payload) {
    final String messageId =
        (payload['messageId'] as String?)?.trim().isNotEmpty == true
            ? (payload['messageId'] as String).trim()
            : _nextMessageId(type);
    final Map<String, dynamic> nextPayload = <String, dynamic>{...payload};
    unawaited(_dispatchReliableRtc(type, messageId, nextPayload));
    _appendLog('Signal ->', '${type.value}#$messageId');
  }

  Future<void> _dispatchReliableRtc(
    RTCVideoCallMessageType type,
    String messageId,
    Map<String, dynamic> payload,
  ) async {
    try {
      await _socketConnectStore.dispatch(
        topic: rtcVideoCallTopic,
        type: type.value,
        localId: messageId,
        payload: payload,
      );
    } catch (error) {
      _appendLog('Ack', '${type.value}#$messageId 发送失败: $error');
    }
  }

  /// 更新会话阶段说明，并追加一条日志。
  void _setStatus(RTCVideoCallPhase phase, String message) {
    emit(state.copyWith(phase: phase, statusMessage: message));
    _appendLog('Call', message);
  }

  /// 维护固定长度的 RTC 调试日志，避免日志无限增长。
  void _appendLog(String tag, String message) {
    final DateTime now = DateTime.now();
    final String time = '${_twoDigits(now.hour)}:${_twoDigits(now.minute)}:${_twoDigits(now.second)}';
    final List<String> logs = <String>[...state.logs, '[$time] $tag $message'];
    if (logs.length > 120) {
      logs.removeAt(0);
    }
    emit(state.copyWith(logs: logs));
  }

  /// 把数字格式化成两位时间片段，便于日志展示。
  String _twoDigits(int value) {
    return value < 10 ? '0$value' : '$value';
  }

  String get _currentToken => _meStore.state.token.trim();

  bool get _hasActiveCallRoom => (state.roomId?.trim().isNotEmpty == true) || state.isInCallFlow;

  bool get hasLocalVideo => localRenderer.srcObject != null;

  bool get hasRemoteVideo => remoteRenderer.srcObject != null;

  Map<String, dynamic> _normalizeIncomingMessage(SocketData socketMessage) {
    return <String, dynamic>{
      'type': socketMessage.type,
      'topic': socketMessage.topic,
      'messageId': socketMessage.localId,
      'localId': socketMessage.localId,
      ...socketMessage.payload,
    };
  }

  String _nextMessageId(RTCVideoCallMessageType type) {
    _outboundMessageSeed += 1;
    return '${type.value}_${DateTime.now().microsecondsSinceEpoch}_$_outboundMessageSeed';
  }

  @override
  Future<void> close() async {
    await _socketSubscription?.cancel();
    await _eventSubscription?.cancel();
    await _disposePeerConnection();
    await _disposeLocalMedia();
    await localRenderer.dispose();
    await remoteRenderer.dispose();
    return super.close();
  }
}
