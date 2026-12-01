enum RTCVideoCallMessageType {
  callInvite,
  callAccept,
  callReject,
  callCancel,
  callHangup,
  callBusy,
  callTimeout,
  callState,
  webrtcOffer,
  webrtcAnswer,
  webrtcIceCandidate,
}

extension RTCVideoCallMessageTypeX on RTCVideoCallMessageType {
  String get value {
    switch (this) {
      case RTCVideoCallMessageType.callInvite:
        return 'call_invite';
      case RTCVideoCallMessageType.callAccept:
        return 'call_accept';
      case RTCVideoCallMessageType.callReject:
        return 'call_reject';
      case RTCVideoCallMessageType.callCancel:
        return 'call_cancel';
      case RTCVideoCallMessageType.callHangup:
        return 'call_hangup';
      case RTCVideoCallMessageType.callBusy:
        return 'call_busy';
      case RTCVideoCallMessageType.callTimeout:
        return 'call_timeout';
      case RTCVideoCallMessageType.callState:
        return 'call_state';
      case RTCVideoCallMessageType.webrtcOffer:
        return 'webrtc_offer';
      case RTCVideoCallMessageType.webrtcAnswer:
        return 'webrtc_answer';
      case RTCVideoCallMessageType.webrtcIceCandidate:
        return 'webrtc_ice_candidate';
    }
  }

  static RTCVideoCallMessageType? fromValue(String? value) {
    switch (value) {
      case 'call_invite':
        return RTCVideoCallMessageType.callInvite;
      case 'call_accept':
        return RTCVideoCallMessageType.callAccept;
      case 'call_reject':
        return RTCVideoCallMessageType.callReject;
      case 'call_cancel':
        return RTCVideoCallMessageType.callCancel;
      case 'call_hangup':
        return RTCVideoCallMessageType.callHangup;
      case 'call_busy':
        return RTCVideoCallMessageType.callBusy;
      case 'call_timeout':
        return RTCVideoCallMessageType.callTimeout;
      case 'call_state':
        return RTCVideoCallMessageType.callState;
      case 'webrtc_offer':
        return RTCVideoCallMessageType.webrtcOffer;
      case 'webrtc_answer':
        return RTCVideoCallMessageType.webrtcAnswer;
      case 'webrtc_ice_candidate':
        return RTCVideoCallMessageType.webrtcIceCandidate;
      default:
        return null;
    }
  }
}

enum RTCVideoCallPhase {
  idle,
  outgoing,
  incoming,
  connecting,
  connected,
  ended,
  rejected,
  busy,
  timeout,
  failed,
}

extension RTCVideoCallPhaseX on RTCVideoCallPhase {
  String get label {
    switch (this) {
      case RTCVideoCallPhase.idle:
        return '空闲';
      case RTCVideoCallPhase.outgoing:
        return '呼叫中';
      case RTCVideoCallPhase.incoming:
        return '来电';
      case RTCVideoCallPhase.connecting:
        return '连接中';
      case RTCVideoCallPhase.connected:
        return '通话中';
      case RTCVideoCallPhase.ended:
        return '已结束';
      case RTCVideoCallPhase.rejected:
        return '已拒绝';
      case RTCVideoCallPhase.busy:
        return '忙线中';
      case RTCVideoCallPhase.timeout:
        return '无人接听';
      case RTCVideoCallPhase.failed:
        return '连接失败';
    }
  }
}
