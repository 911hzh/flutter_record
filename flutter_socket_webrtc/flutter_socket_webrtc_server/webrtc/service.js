const { WEBRTC_TOPIC, WebRtcMessageType } = require('./protocol');

class WebRtcSignalingService {
  constructor({
    authenticatedClients,
    sendWsMessage,
    sendAck,
    rememberAckRoute,
    now,
    getMockUserByToken,
    getRoomMembers,
    getRoomIdForToken,
  }) {
    this.authenticatedClients = authenticatedClients;
    this.sendWsMessage = sendWsMessage;
    this.sendAck = sendAck;
    this.rememberAckRoute = rememberAckRoute;
    this.now = now;
    this.getMockUserByToken = getMockUserByToken;
    this.getRoomMembers = getRoomMembers;
    this.getRoomIdForToken = getRoomIdForToken;
    this.sessionsById = new Map();
    this.sessionIdByToken = new Map();
  }

  handleMessage(socket, message) {
    if (!socket.isAuthenticated || !socket.authToken) {
      this.sendWsMessage(socket, 'error', {
        topic: WEBRTC_TOPIC,
        message: '请先完成连接鉴权后再发起音视频通话',
        timestamp: this.now(),
      });
      return;
    }

    switch (message.type) {
      case WebRtcMessageType.callInvite:
        this.handleInvite(socket, message);
        break;
      case WebRtcMessageType.callAccept:
        this.handleAccept(socket, message);
        break;
      case WebRtcMessageType.callReject:
        this.handleReject(socket, message);
        break;
      case WebRtcMessageType.callCancel:
        this.handleCancel(socket, message);
        break;
      case WebRtcMessageType.callHangup:
        this.handleHangup(socket, message);
        break;
      case WebRtcMessageType.webrtcOffer:
      case WebRtcMessageType.webrtcAnswer:
      case WebRtcMessageType.webrtcIceCandidate:
        this.relayRtcSignal(socket, message);
        break;
      default:
        this.sendWsMessage(socket, 'error', {
          topic: WEBRTC_TOPIC,
          message: `不支持的音视频消息类型: ${message.type}`,
          timestamp: this.now(),
        });
        break;
    }
  }

  handleInvite(socket, message) {
    const payload = message.payload && typeof message.payload === 'object' ? message.payload : {};
    const callerToken = socket.authToken;
    const localId =
      typeof message.localId === 'string' && message.localId.trim()
        ? message.localId.trim()
        : `server_${Date.now()}`;
    const roomId =
      typeof payload.roomId === 'string' && payload.roomId.trim()
        ? payload.roomId.trim()
        : this.getRoomIdForToken(callerToken);
    let calleeToken = typeof payload.to === 'string' ? payload.to.trim() : '';
    const mediaType = typeof payload.mediaType === 'string' ? payload.mediaType.trim() : 'video';
    if (calleeToken === callerToken) {
      this.sendError(socket, '不能呼叫自己');
      return;
    }

    if (!calleeToken) {
      const roomMemberTokens = Array.from(this.getRoomMembers(roomId)).filter(
        (token) => token !== callerToken,
      );
      if (roomMemberTokens.length === 0) {
        this.sendError(socket, `room ${roomId} 当前没有其他可呼叫成员`);
        return;
      }
      if (roomMemberTokens.length > 1) {
        this.sendError(socket, `room ${roomId} 当前有多个成员，请显式指定接收方`);
        return;
      }
      [calleeToken] = roomMemberTokens;
    }

    if (!this.getMockUserByToken(calleeToken)) {
      this.sendError(socket, `接收方 token ${calleeToken} 不存在`);
      return;
    }
    if (this.isBusy(callerToken) || this.isBusy(calleeToken)) {
      this.sendWsMessage(socket, WebRtcMessageType.callBusy, {
        topic: WEBRTC_TOPIC,
        from: calleeToken,
        to: callerToken,
        message: `${calleeToken} 当前忙线中`,
        timestamp: this.now(),
      });
      return;
    }

    const sessionId = this.createSessionId(callerToken, calleeToken);
    const session = {
      sessionId,
      callerToken,
      calleeToken,
      roomId,
      mediaType,
      state: 'ringing',
      createdAt: this.now(),
    };
    this.sessionsById.set(sessionId, session);
    this.sessionIdByToken.set(callerToken, sessionId);
    this.sessionIdByToken.set(calleeToken, sessionId);

    const calleeSocket = this.authenticatedClients.get(calleeToken);
    if (!calleeSocket || calleeSocket.readyState !== 1) {
      this.sessionsById.delete(sessionId);
      this.sessionIdByToken.delete(callerToken);
      this.sessionIdByToken.delete(calleeToken);
      this.sendWsMessage(socket, WebRtcMessageType.callTimeout, {
        topic: WEBRTC_TOPIC,
        sessionId,
        from: calleeToken,
        to: callerToken,
        message: `${calleeToken} 当前不在线，无法发起实时视频`,
        timestamp: this.now(),
      });
      return;
    }

    this.sendWsMessage(calleeSocket, WebRtcMessageType.callInvite, {
      topic: WEBRTC_TOPIC,
      localId,
      sessionId,
      roomId,
      from: callerToken,
      to: calleeToken,
      mediaType,
      message: `${callerToken} 邀请你进行${mediaType === 'video' ? '视频' : '语音'}通话`,
      timestamp: this.now(),
    });
    this.sendWsMessage(socket, WebRtcMessageType.callState, {
      topic: WEBRTC_TOPIC,
      sessionId,
      roomId,
      from: callerToken,
      to: calleeToken,
      state: session.state,
      mediaType,
      message: '呼叫已发出，等待对方接听',
      timestamp: this.now(),
    });
    this.rememberAckRoute(localId, {
      senderToken: callerToken,
      sourceTopic: WEBRTC_TOPIC,
      roomId,
      sessionId,
    });
    this.sendAck(socket, {
      localId,
      ackStatus: 'server_received',
      sourceTopic: WEBRTC_TOPIC,
      roomId,
      sessionId,
      from: 'server',
      to: callerToken,
      message: '音视频消息已由服务器接收',
    });
  }

  handleAccept(socket, message) {
    const payload = message.payload && typeof message.payload === 'object' ? message.payload : {};
    const localId =
      typeof message.localId === 'string' && message.localId.trim()
        ? message.localId.trim()
        : `server_${Date.now()}`;
    const session = this.getSessionForToken(socket.authToken, payload.sessionId);
    if (!session) {
      this.sendError(socket, '接听失败，未找到通话会话');
      return;
    }
    if (session.calleeToken !== socket.authToken) {
      this.sendError(socket, '只有被叫方可以接听');
      return;
    }

    session.state = 'connecting';
    this.rememberAckRoute(localId, {
      senderToken: socket.authToken,
      sourceTopic: WEBRTC_TOPIC,
      roomId: session.roomId,
      sessionId: session.sessionId,
    });
    this.notifyBoth(session, WebRtcMessageType.callAccept, {
      localId,
      sessionId: session.sessionId,
      roomId: session.roomId,
      from: socket.authToken,
      to: this.getPeerToken(session, socket.authToken),
      mediaType: session.mediaType,
      message: `${socket.authToken} 已接听，开始建立 WebRTC 连接`,
    });
    this.sendAck(socket, {
      localId,
      ackStatus: 'server_received',
      sourceTopic: WEBRTC_TOPIC,
      roomId: session.roomId,
      sessionId: session.sessionId,
      from: 'server',
      to: socket.authToken,
      message: '音视频消息已由服务器接收',
    });
  }

  handleReject(socket, message) {
    const payload = message.payload && typeof message.payload === 'object' ? message.payload : {};
    const localId =
      typeof message.localId === 'string' && message.localId.trim()
        ? message.localId.trim()
        : `server_${Date.now()}`;
    const session = this.getSessionForToken(socket.authToken, payload.sessionId);
    if (!session) {
      this.sendError(socket, '拒绝失败，未找到通话会话');
      return;
    }

    this.rememberAckRoute(localId, {
      senderToken: socket.authToken,
      sourceTopic: WEBRTC_TOPIC,
      roomId: session.roomId,
      sessionId: session.sessionId,
    });
    this.notifyPeer(session, socket.authToken, WebRtcMessageType.callReject, {
      localId,
      sessionId: session.sessionId,
      roomId: session.roomId,
      from: socket.authToken,
      to: this.getPeerToken(session, socket.authToken),
      mediaType: session.mediaType,
      message: `${socket.authToken} 已拒绝通话`,
    });
    this.sendAck(socket, {
      localId,
      ackStatus: 'server_received',
      sourceTopic: WEBRTC_TOPIC,
      roomId: session.roomId,
      sessionId: session.sessionId,
      from: 'server',
      to: socket.authToken,
      message: '音视频消息已由服务器接收',
    });
    this.disposeSession(session.sessionId);
  }

  handleCancel(socket, message) {
    const payload = message.payload && typeof message.payload === 'object' ? message.payload : {};
    const localId =
      typeof message.localId === 'string' && message.localId.trim()
        ? message.localId.trim()
        : `server_${Date.now()}`;
    const session = this.getSessionForToken(socket.authToken, payload.sessionId);
    if (!session) {
      this.sendError(socket, '取消失败，未找到通话会话');
      return;
    }

    this.rememberAckRoute(localId, {
      senderToken: socket.authToken,
      sourceTopic: WEBRTC_TOPIC,
      roomId: session.roomId,
      sessionId: session.sessionId,
    });
    this.notifyPeer(session, socket.authToken, WebRtcMessageType.callCancel, {
      localId,
      sessionId: session.sessionId,
      roomId: session.roomId,
      from: socket.authToken,
      to: this.getPeerToken(session, socket.authToken),
      mediaType: session.mediaType,
      message: `${socket.authToken} 已取消通话`,
    });
    this.sendAck(socket, {
      localId,
      ackStatus: 'server_received',
      sourceTopic: WEBRTC_TOPIC,
      roomId: session.roomId,
      sessionId: session.sessionId,
      from: 'server',
      to: socket.authToken,
      message: '音视频消息已由服务器接收',
    });
    this.disposeSession(session.sessionId);
  }

  handleHangup(socket, message) {
    const payload = message.payload && typeof message.payload === 'object' ? message.payload : {};
    const localId =
      typeof message.localId === 'string' && message.localId.trim()
        ? message.localId.trim()
        : `server_${Date.now()}`;
    const session = this.getSessionForToken(socket.authToken, payload.sessionId);
    if (!session) {
      this.sendError(socket, '挂断失败，未找到通话会话');
      return;
    }

    this.rememberAckRoute(localId, {
      senderToken: socket.authToken,
      sourceTopic: WEBRTC_TOPIC,
      roomId: session.roomId,
      sessionId: session.sessionId,
    });
    this.notifyPeer(session, socket.authToken, WebRtcMessageType.callHangup, {
      localId,
      sessionId: session.sessionId,
      roomId: session.roomId,
      from: socket.authToken,
      to: this.getPeerToken(session, socket.authToken),
      mediaType: session.mediaType,
      message: `${socket.authToken} 已挂断`,
    });
    this.sendAck(socket, {
      localId,
      ackStatus: 'server_received',
      sourceTopic: WEBRTC_TOPIC,
      roomId: session.roomId,
      sessionId: session.sessionId,
      from: 'server',
      to: socket.authToken,
      message: '音视频消息已由服务器接收',
    });
    this.disposeSession(session.sessionId);
  }

  relayRtcSignal(socket, message) {
    const payload = message.payload && typeof message.payload === 'object' ? message.payload : {};
    const localId =
      typeof message.localId === 'string' && message.localId.trim()
        ? message.localId.trim()
        : `server_${Date.now()}`;
    const session = this.getSessionForToken(socket.authToken, payload.sessionId);
    if (!session) {
      this.sendError(socket, '未找到对应的 WebRTC 会话');
      return;
    }

    if (message.type === WebRtcMessageType.webrtcAnswer) {
      session.state = 'connected';
    }

    this.rememberAckRoute(localId, {
      senderToken: socket.authToken,
      sourceTopic: WEBRTC_TOPIC,
      roomId: session.roomId,
      sessionId: session.sessionId,
    });
    this.notifyPeer(session, socket.authToken, message.type, {
      localId,
      sessionId: session.sessionId,
      roomId: session.roomId,
      from: socket.authToken,
      to: this.getPeerToken(session, socket.authToken),
      mediaType: session.mediaType,
      sdp: payload.sdp,
      candidate: payload.candidate,
      sdpMid: payload.sdpMid,
      sdpMLineIndex: payload.sdpMLineIndex,
      state: session.state,
      timestamp: this.now(),
    });
    this.sendAck(socket, {
      localId,
      ackStatus: 'server_received',
      sourceTopic: WEBRTC_TOPIC,
      roomId: session.roomId,
      sessionId: session.sessionId,
      from: 'server',
      to: socket.authToken,
      message: '音视频消息已由服务器接收',
    });
  }

  handleSocketClosed(socket) {
    const sessionId = socket.authToken ? this.sessionIdByToken.get(socket.authToken) : null;
    if (!sessionId) {
      return;
    }

    const session = this.sessionsById.get(sessionId);
    if (!session) {
      return;
    }

    this.notifyPeer(session, socket.authToken, WebRtcMessageType.callHangup, {
      sessionId: session.sessionId,
      from: socket.authToken,
      to: this.getPeerToken(session, socket.authToken),
      mediaType: session.mediaType,
      message: `${socket.authToken} 已离线，通话结束`,
    });
    this.disposeSession(session.sessionId);
  }

  sendError(socket, message) {
    this.sendWsMessage(socket, 'error', {
      topic: WEBRTC_TOPIC,
      message,
      timestamp: this.now(),
    });
  }

  notifyBoth(session, type, payload) {
    this.notifyToken(session.callerToken, type, payload);
    this.notifyToken(session.calleeToken, type, payload);
  }

  notifyPeer(session, currentToken, type, payload) {
    this.notifyToken(this.getPeerToken(session, currentToken), type, payload);
  }

  notifyToken(token, type, payload) {
    const peerSocket = this.authenticatedClients.get(token);
    if (!peerSocket || peerSocket.readyState !== 1) {
      return;
    }
    this.sendWsMessage(peerSocket, type, {
      topic: WEBRTC_TOPIC,
      ...payload,
      timestamp: payload.timestamp ?? this.now(),
    });
  }

  getSessionForToken(token, sessionId) {
    const resolvedSessionId =
      typeof sessionId === 'string' && sessionId.trim()
        ? sessionId.trim()
        : this.sessionIdByToken.get(token);
    if (!resolvedSessionId) {
      return null;
    }
    return this.sessionsById.get(resolvedSessionId) ?? null;
  }

  getPeerToken(session, token) {
    return session.callerToken === token ? session.calleeToken : session.callerToken;
  }

  isBusy(token) {
    return this.sessionIdByToken.has(token);
  }

  disposeSession(sessionId) {
    const session = this.sessionsById.get(sessionId);
    if (!session) {
      return;
    }
    this.sessionIdByToken.delete(session.callerToken);
    this.sessionIdByToken.delete(session.calleeToken);
    this.sessionsById.delete(sessionId);
  }

  createSessionId(callerToken, calleeToken) {
    return `${callerToken}_${calleeToken}_${Date.now()}`;
  }
}

module.exports = {
  WebRtcSignalingService,
};
