import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

class RTCVideoPreviewState {
  const RTCVideoPreviewState({
    required this.isBusy,
    required this.hasLocalVideo,
    required this.microphoneEnabled,
    required this.cameraEnabled,
    required this.statusMessage,
    required this.errorMessage,
  });

  const RTCVideoPreviewState.initial()
    : isBusy = false,
      hasLocalVideo = false,
      microphoneEnabled = true,
      cameraEnabled = true,
      statusMessage = '准备初始化本地预览...',
      errorMessage = null;

  final bool isBusy;
  final bool hasLocalVideo;
  final bool microphoneEnabled;
  final bool cameraEnabled;
  final String statusMessage;
  final String? errorMessage;

  String get displayMessage => errorMessage ?? statusMessage;

  RTCVideoPreviewState copyWith({
    bool? isBusy,
    bool? hasLocalVideo,
    bool? microphoneEnabled,
    bool? cameraEnabled,
    String? statusMessage,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return RTCVideoPreviewState(
      isBusy: isBusy ?? this.isBusy,
      hasLocalVideo: hasLocalVideo ?? this.hasLocalVideo,
      microphoneEnabled: microphoneEnabled ?? this.microphoneEnabled,
      cameraEnabled: cameraEnabled ?? this.cameraEnabled,
      statusMessage: statusMessage ?? this.statusMessage,
      errorMessage: clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class RTCVideoPreviewBloc extends Cubit<RTCVideoPreviewState> {
  RTCVideoPreviewBloc() : super(const RTCVideoPreviewState.initial()) {
    unawaited(_bootstrap());
  }

  final RTCVideoRenderer localRenderer = RTCVideoRenderer();

  MediaStream? _localStream;
  bool _rendererReady = false;

  Future<void> _bootstrap() async {
    try {
      await localRenderer.initialize();
      _rendererReady = true;
      await startPreview();
    } catch (error) {
      if (isClosed) {
        return;
      }
      emit(
        state.copyWith(
          statusMessage: '初始化失败',
          errorMessage: '初始化预览失败: $error',
        ),
      );
    }
  }

  Future<void> startPreview() async {
    if (state.isBusy || !_rendererReady) {
      return;
    }

    emit(
      state.copyWith(
        isBusy: true,
        statusMessage: '正在申请摄像头和麦克风权限...',
        clearErrorMessage: true,
      ),
    );

    try {
      await _disposeLocalStream();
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
      if (isClosed) {
        return;
      }
      emit(
        state.copyWith(
          isBusy: false,
          hasLocalVideo: stream.getVideoTracks().isNotEmpty,
          microphoneEnabled: true,
          cameraEnabled: true,
          statusMessage: '本地预览已开启，你现在看到的是当前设备采集到的本地视频流',
          clearErrorMessage: true,
        ),
      );
    } catch (error) {
      if (isClosed) {
        return;
      }
      emit(
        state.copyWith(
          isBusy: false,
          hasLocalVideo: false,
          statusMessage: '未能获取本地媒体流',
          errorMessage: '开启本地预览失败: $error',
        ),
      );
    }
  }

  Future<void> stopPreview() async {
    if (state.isBusy) {
      return;
    }
    emit(
      state.copyWith(
        isBusy: true,
        statusMessage: '正在关闭本地预览...',
        clearErrorMessage: true,
      ),
    );
    await _disposeLocalStream();
    if (isClosed) {
      return;
    }
    emit(
      state.copyWith(
        isBusy: false,
        hasLocalVideo: false,
        microphoneEnabled: true,
        cameraEnabled: true,
        statusMessage: '本地预览已关闭',
        clearErrorMessage: true,
      ),
    );
  }

  Future<void> toggleMicrophone() async {
    final MediaStream? stream = _localStream;
    if (stream == null) {
      return;
    }
    final bool nextEnabled = !state.microphoneEnabled;
    for (final MediaStreamTrack track in stream.getAudioTracks()) {
      track.enabled = nextEnabled;
    }
    if (isClosed) {
      return;
    }
    emit(
      state.copyWith(
        microphoneEnabled: nextEnabled,
        statusMessage: nextEnabled ? '麦克风已开启' : '麦克风已静音',
        clearErrorMessage: true,
      ),
    );
  }

  Future<void> toggleCamera() async {
    final MediaStream? stream = _localStream;
    if (stream == null) {
      return;
    }
    final bool nextEnabled = !state.cameraEnabled;
    for (final MediaStreamTrack track in stream.getVideoTracks()) {
      track.enabled = nextEnabled;
    }
    if (isClosed) {
      return;
    }
    emit(
      state.copyWith(
        cameraEnabled: nextEnabled,
        statusMessage: nextEnabled ? '摄像头已开启' : '摄像头已关闭',
        clearErrorMessage: true,
      ),
    );
  }

  Future<void> switchCamera() async {
    final MediaStream? stream = _localStream;
    if (stream == null || stream.getVideoTracks().isEmpty) {
      return;
    }
    emit(state.copyWith(statusMessage: '正在切换前后摄像头...', clearErrorMessage: true));
    await Helper.switchCamera(stream.getVideoTracks().first, null, stream);
    if (isClosed) {
      return;
    }
    emit(state.copyWith(statusMessage: '摄像头切换完成', clearErrorMessage: true));
  }

  Future<void> _disposeLocalStream() async {
    final MediaStream? stream = _localStream;
    if (stream == null) {
      localRenderer.srcObject = null;
      return;
    }
    localRenderer.srcObject = null;
    for (final MediaStreamTrack track in stream.getTracks()) {
      track.stop();
    }
    await stream.dispose();
    _localStream = null;
  }

  @override
  Future<void> close() async {
    await _disposeLocalStream();
    if (_rendererReady) {
      await localRenderer.dispose();
      _rendererReady = false;
    }
    await super.close();
  }
}
