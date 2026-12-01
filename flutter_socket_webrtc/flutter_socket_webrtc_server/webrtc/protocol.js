const WEBRTC_TOPIC = '/webrtc';

const WebRtcMessageType = Object.freeze({
  callInvite: 'call_invite',
  callAccept: 'call_accept',
  callReject: 'call_reject',
  callCancel: 'call_cancel',
  callHangup: 'call_hangup',
  callBusy: 'call_busy',
  callTimeout: 'call_timeout',
  webrtcOffer: 'webrtc_offer',
  webrtcAnswer: 'webrtc_answer',
  webrtcIceCandidate: 'webrtc_ice_candidate',
  callState: 'call_state',
});

function isWebRtcMessageType(type) {
  return Object.values(WebRtcMessageType).includes(type);
}

module.exports = {
  WEBRTC_TOPIC,
  WebRtcMessageType,
  isWebRtcMessageType,
};
