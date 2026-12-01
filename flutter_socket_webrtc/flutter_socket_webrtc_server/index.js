const net = require('net');
const dgram = require('dgram');
const http = require('http');
const { WebSocketServer, WebSocket } = require('ws');
const {
  CHAT_TOPIC,
  ACK_TOPIC,
  DEFAULT_CHAT_ROOM_ID,
  safeParseMessage,
  toWireMessage,
  isSupportedToken,
  getMockUserByToken,
  getPeerToken,
} = require('./chat-protocol');
const { isWebRtcMessageType } = require('./webrtc/protocol');
const { WebRtcSignalingService } = require('./webrtc/service');

const TCP_PORT = 9001;
const UDP_PORT = 9002;
const WS_PORT = 8082;
const HEARTBEAT_INTERVAL_MS = 30000;
const ACK_STATUS_SERVER_RECEIVED = 'server_received';
const ACK_STATUS_RECEIVER_RECEIVED = 'receiver_received';

const now = () => new Date().toISOString();

const tcpServer = net.createServer((socket) => {
  const remote = `${socket.remoteAddress}:${socket.remotePort}`;
  console.log(`[${now()}] [TCP] client connected -> ${remote}`);

  socket.write(
    `[TCP] connected. TCP is a reliable ordered byte stream. You sent to ${TCP_PORT}.\n`,
  );

  socket.on('data', (buffer) => {
    const message = buffer.toString('utf8').trim();
    console.log(`[${now()}] [TCP] received from ${remote}: ${message}`);
    socket.write(`[TCP ECHO ${now()}] ${message}\n`);
  });

  socket.on('close', () => {
    console.log(`[${now()}] [TCP] client disconnected -> ${remote}`);
  });

  socket.on('error', (error) => {
    console.error(`[${now()}] [TCP] socket error from ${remote}:`, error.message);
  });
});

tcpServer.listen(TCP_PORT, '0.0.0.0', () => {
  console.log(`[${now()}] TCP server listening on 0.0.0.0:${TCP_PORT}`);
});

const udpServer = dgram.createSocket('udp4');

udpServer.on('listening', () => {
  const address = udpServer.address();
  console.log(`[${now()}] UDP server listening on ${address.address}:${address.port}`);
});

udpServer.on('message', (msg, rinfo) => {
  const message = msg.toString('utf8').trim();
  console.log(`[${now()}] [UDP] received from ${rinfo.address}:${rinfo.port}: ${message}`);

  const response = Buffer.from(`[UDP ECHO ${now()}] ${message}`);
  udpServer.send(response, rinfo.port, rinfo.address);
});

udpServer.on('error', (error) => {
  console.error(`[${now()}] [UDP] server error:`, error.message);
});

udpServer.bind(UDP_PORT, '0.0.0.0');

const wsHttpServer = http.createServer();
const wsServer = new WebSocketServer({ noServer: true });
const authenticatedClients = new Map();
const pendingMessagesByToken = new Map();
const roomMembersById = new Map();
const roomIdByToken = new Map();
const outboundAckRoutesByLocalId = new Map();
const ackSimulationStateByLocalId = new Map();
const webRtcSignalingService = new WebRtcSignalingService({
  authenticatedClients,
  sendWsMessage,
  sendAck,
  rememberAckRoute,
  now,
  getMockUserByToken,
  getRoomMembers,
  getRoomIdForToken,
});

function sendWsMessage(socket, type, payload = {}) {
  if (socket.readyState !== WebSocket.OPEN) {
    return;
  }
  const topic = typeof payload.topic === 'string' ? payload.topic.trim() : '';
  const localId =
    typeof payload.localId === 'string' && payload.localId.trim()
      ? payload.localId.trim()
      : `server_${Date.now()}`;
  const nextPayload = { ...payload };
  delete nextPayload.topic;
  delete nextPayload.localId;
  socket.send(
    toWireMessage({
      type,
      topic,
      localId,
      payload: nextPayload,
    }),
  );
}

function sendAck(socket, {
  localId,
  serverId,
  ackStatus,
  sourceTopic,
  roomId,
  sessionId,
  from,
  to,
  message,
  mockAck,
}) {
  if (!socket || !localId) {
    return;
  }

  const ackMessage = {
    type: 'ack',
    topic: ACK_TOPIC,
    localId,
    payload: {
      localId,
      serverId: serverId ?? '',
      timestamp: Date.now(),
      code: ackStatus === 'failed' ? 4001 : 200,
      errorMsg: ackStatus === 'failed' ? (message ?? 'ACK 失败') : '',
      ackStatus,
      sourceTopic,
      roomId,
      sessionId,
      from,
      to,
      message,
    },
  };
  const ackMockResult = resolveAckMockBehavior(localId, ackStatus, mockAck);
  if (ackMockResult.shouldDrop) {
    console.warn(
      `[${now()}] [WS][ACK-MOCK] drop ack localId=${localId} ackStatus=${ackStatus}`,
    );
    return;
  }

  const sendAction = () => {
    if (socket.readyState !== WebSocket.OPEN) {
      return;
    }
    socket.send(toWireMessage(ackMessage));
  };

  if (ackMockResult.delayMs > 0) {
    console.log(
      `[${now()}] [WS][ACK-MOCK] delay ack localId=${localId} ackStatus=${ackStatus} delayMs=${ackMockResult.delayMs}`,
    );
    setTimeout(sendAction, ackMockResult.delayMs);
    return;
  }

  sendAction();
}

function rememberAckRoute(localId, route) {
  if (typeof localId !== 'string' || !localId.trim()) {
    return;
  }
  const normalizedLocalId = localId.trim();
  const normalizedRoute = {
    ...route,
    mockAck: normalizeMockAckConfig(route?.mockAck),
  };
  outboundAckRoutesByLocalId.set(normalizedLocalId, normalizedRoute);

  if (normalizedRoute.mockAck && !ackSimulationStateByLocalId.has(normalizedLocalId)) {
    ackSimulationStateByLocalId.set(normalizedLocalId, {
      dropServerAckCount: normalizedRoute.mockAck.dropServerAckCount,
      dropReceiverAckCount: normalizedRoute.mockAck.dropReceiverAckCount,
    });
  }
}

function normalizeMockAckConfig(rawMockAck) {
  if (!rawMockAck || typeof rawMockAck !== 'object') {
    return null;
  }

  const mockAck = {
    serverDelayMs: normalizeNonNegativeInt(rawMockAck.serverDelayMs),
    receiverDelayMs: normalizeNonNegativeInt(rawMockAck.receiverDelayMs),
    dropServerAckCount: normalizeNonNegativeInt(rawMockAck.dropServerAckCount),
    dropReceiverAckCount: normalizeNonNegativeInt(rawMockAck.dropReceiverAckCount),
  };

  const hasEffectiveRule =
    mockAck.serverDelayMs > 0 ||
    mockAck.receiverDelayMs > 0 ||
    mockAck.dropServerAckCount > 0 ||
    mockAck.dropReceiverAckCount > 0;

  return hasEffectiveRule ? mockAck : null;
}

function normalizeNonNegativeInt(value) {
  if (typeof value === 'number' && Number.isFinite(value)) {
    return Math.max(0, Math.trunc(value));
  }
  if (typeof value === 'string' && value.trim()) {
    const parsed = Number.parseInt(value.trim(), 10);
    if (Number.isFinite(parsed)) {
      return Math.max(0, parsed);
    }
  }
  return 0;
}

function resolveAckMockBehavior(localId, ackStatus, mockAck) {
  if (!mockAck) {
    return { shouldDrop: false, delayMs: 0 };
  }

  const simulationState = ackSimulationStateByLocalId.get(localId);
  if (ackStatus === ACK_STATUS_SERVER_RECEIVED) {
    if (simulationState && simulationState.dropServerAckCount > 0) {
      simulationState.dropServerAckCount -= 1;
      return { shouldDrop: true, delayMs: 0 };
    }
    return { shouldDrop: false, delayMs: mockAck.serverDelayMs };
  }

  if (ackStatus === ACK_STATUS_RECEIVER_RECEIVED) {
    if (simulationState && simulationState.dropReceiverAckCount > 0) {
      simulationState.dropReceiverAckCount -= 1;
      return { shouldDrop: true, delayMs: 0 };
    }
    return { shouldDrop: false, delayMs: mockAck.receiverDelayMs };
  }

  return { shouldDrop: false, delayMs: 0 };
}

function unregisterSocket(socket) {
  if (socket.authToken) {
    removeTokenFromRoom(socket.authToken);
  }
  if (socket.authToken && authenticatedClients.get(socket.authToken) === socket) {
    authenticatedClients.delete(socket.authToken);
  }
  socket.authToken = null;
  socket.userProfile = null;
  socket.topic = null;
  socket.roomId = null;
  socket.isAuthenticated = false;
}

function getRoomMembers(roomId) {
  return roomMembersById.get(roomId) ?? new Set();
}

function getRoomIdForToken(token) {
  return roomIdByToken.get(token) ?? DEFAULT_CHAT_ROOM_ID;
}

function assignTokenToRoom(token, roomId) {
  const nextRoomId =
    typeof roomId === 'string' && roomId.trim()
      ? roomId.trim()
      : DEFAULT_CHAT_ROOM_ID;
  const previousRoomId = roomIdByToken.get(token);
  if (previousRoomId === nextRoomId) {
    return nextRoomId;
  }

  if (previousRoomId) {
    const previousMembers = roomMembersById.get(previousRoomId);
    previousMembers?.delete(token);
    if (previousMembers && previousMembers.size === 0) {
      roomMembersById.delete(previousRoomId);
    }
  }

  roomIdByToken.set(token, nextRoomId);
  const nextMembers = roomMembersById.get(nextRoomId) ?? new Set();
  nextMembers.add(token);
  roomMembersById.set(nextRoomId, nextMembers);
  return nextRoomId;
}

function removeTokenFromRoom(token) {
  const roomId = roomIdByToken.get(token);
  if (!roomId) {
    return;
  }

  roomIdByToken.delete(token);
  const members = roomMembersById.get(roomId);
  members?.delete(token);
  if (members && members.size === 0) {
    roomMembersById.delete(roomId);
  }
}

function enqueuePendingMessage(receiverToken, payload) {
  const pendingMessages = pendingMessagesByToken.get(receiverToken) ?? [];
  pendingMessages.push(payload);
  pendingMessagesByToken.set(receiverToken, pendingMessages);
}

function flushPendingMessages(token, socket) {
  const pendingMessages = pendingMessagesByToken.get(token);
  if (!pendingMessages || pendingMessages.length === 0) {
    return;
  }

  pendingMessagesByToken.delete(token);

  pendingMessages.forEach((payload) => {
    sendWsMessage(socket, 'chat', {
      ...payload,
      offlineDelivery: true,
      deliveredAt: now(),
    });
  });

  sendWsMessage(socket, 'system', {
    topic: CHAT_TOPIC,
    message: `已补发 ${pendingMessages.length} 条离线消息`,
    timestamp: now(),
  });

  console.log(
    `[${now()}] [WS] flushed ${pendingMessages.length} pending messages for ${token}`,
  );
}

function heartbeat() {
  this.isAlive = true;
}

function registerAuthenticatedSocket(socket, request, token, mockUser) {
  const previousClient = authenticatedClients.get(token);
  if (previousClient && previousClient !== socket) {
    sendWsMessage(previousClient, 'system', {
      topic: CHAT_TOPIC,
      message: `${token} 已在另一端重新登录，当前连接将断开`,
      timestamp: now(),
    });
    previousClient.close(4003, 'token re-login');
    unregisterSocket(previousClient);
  }

  socket.authToken = token;
  socket.userProfile = mockUser;
  socket.topic = CHAT_TOPIC;
  socket.roomId = assignTokenToRoom(token, DEFAULT_CHAT_ROOM_ID);
  socket.isAuthenticated = true;
  authenticatedClients.set(token, socket);

  flushPendingMessages(token, socket);

  sendWsMessage(socket, 'system', {
    topic: CHAT_TOPIC,
    message: `WebSocket 已连接，当前用户为 ${mockUser.name}，token 为 ${token}`,
    timestamp: now(),
  });

  console.log(
    `[${now()}] [WS] connect auth success -> token=${token}, ip=${request.socket.remoteAddress}`,
  );
}

function handleChat(socket, message) {
  const payload = message.payload && typeof message.payload === 'object' ? message.payload : {};
  const mockAck = normalizeMockAckConfig(payload.mockAck);
  if (!socket.isAuthenticated) {
    sendWsMessage(socket, 'error', {
      topic: CHAT_TOPIC,
      message: '请先完成认证后再发送聊天消息',
      timestamp: now(),
    });
    return;
  }

  if (message.topic !== CHAT_TOPIC) {
    sendWsMessage(socket, 'error', {
      topic: CHAT_TOPIC,
      message: `当前只支持 topic ${CHAT_TOPIC}`,
      timestamp: now(),
    });
    return;
  }

  const roomId = typeof payload.roomId === 'string' && payload.roomId.trim()
    ? payload.roomId.trim()
    : socket.roomId ?? roomIdByToken.get(socket.authToken) ?? DEFAULT_CHAT_ROOM_ID;
  const data = payload.data && typeof payload.data === 'object' ? payload.data : {};
  const localId =
    typeof message.localId === 'string' && message.localId.trim()
      ? message.localId.trim()
      : `server_${Date.now()}`;
  const clientMessageId =
    typeof payload.clientMessageId === 'string'
      ? payload.clientMessageId.trim()
      : typeof data.clientMessageId === 'string'
        ? data.clientMessageId.trim()
        : `server_${Date.now()}`;
  const serverId = `chat_${Date.now()}`;
  const content =
    typeof data.content === 'string'
      ? data.content.trim()
      : typeof payload.content === 'string'
        ? payload.content.trim()
        : '';
  if (!content) {
    sendWsMessage(socket, 'error', {
      topic: CHAT_TOPIC,
      roomId,
      message: '消息内容不能为空',
      timestamp: now(),
    });
    return;
  }

  const senderToken = socket.authToken;
  socket.roomId = assignTokenToRoom(senderToken, roomId);
  const receiverTokens = Array.from(getRoomMembers(roomId)).filter(
    (token) => token !== senderToken,
  );
  const outboundPayload = {
    topic: CHAT_TOPIC,
    localId,
    roomId,
    from: senderToken,
    clientMessageId,
    serverId,
    content,
    data: {
      ...data,
      content,
      clientMessageId,
    },
    timestamp: now(),
    offlineDelivery: false,
  };

  let onlineRecipientCount = 0;
  let offlineRecipientCount = 0;

  rememberAckRoute(localId, {
    senderToken,
    sourceTopic: CHAT_TOPIC,
    roomId,
    mockAck,
  });

  receiverTokens.forEach((receiverToken) => {
    const nextPayload = { ...outboundPayload, to: receiverToken };
    const peerSocket = authenticatedClients.get(receiverToken);
    if (peerSocket && peerSocket.readyState === WebSocket.OPEN && peerSocket.isAuthenticated) {
      sendWsMessage(peerSocket, 'chat', nextPayload);
      onlineRecipientCount += 1;
      return;
    }

    enqueuePendingMessage(receiverToken, nextPayload);
    offlineRecipientCount += 1;
  });

  sendAck(socket, {
    localId,
    serverId,
    ackStatus: ACK_STATUS_SERVER_RECEIVED,
    sourceTopic: CHAT_TOPIC,
    roomId,
    from: 'server',
    to: senderToken,
    message: `消息已由服务器接收，online=${onlineRecipientCount}, offline=${offlineRecipientCount}`,
    mockAck,
  });

  console.log(
    `[${now()}] [WS] routed chat ${senderToken} -> room ${roomId}: ${content} (online=${onlineRecipientCount}, offline=${offlineRecipientCount})`,
  );
}

function handleAck(socket, message) {
  const payload = message.payload && typeof message.payload === 'object' ? message.payload : {};
  if (!socket.isAuthenticated || !socket.authToken) {
    return;
  }

  if (message.topic !== ACK_TOPIC || message.type !== 'ack') {
    return;
  }

  const localId =
    typeof message.localId === 'string' && message.localId.trim()
      ? message.localId.trim()
      : '';
  if (!localId) {
    return;
  }

  const route = outboundAckRoutesByLocalId.get(localId);
  if (!route) {
    return;
  }

  const senderSocket = authenticatedClients.get(route.senderToken);
  if (!senderSocket || senderSocket.readyState !== WebSocket.OPEN) {
    return;
  }

  sendAck(senderSocket, {
    localId,
    serverId:
      typeof payload.serverId === 'string' && payload.serverId.trim()
        ? payload.serverId.trim()
        : '',
    ackStatus:
      typeof payload.ackStatus === 'string' && payload.ackStatus.trim()
        ? payload.ackStatus.trim()
        : ACK_STATUS_RECEIVER_RECEIVED,
    sourceTopic: route.sourceTopic,
    roomId: route.roomId,
    sessionId: route.sessionId,
    from: socket.authToken,
    to: route.senderToken,
    message: `${socket.authToken} 已确认接收`,
    mockAck: route.mockAck,
  });
}

wsServer.on('connection', (socket, request) => {
  socket.isAlive = true;
  socket.isAuthenticated = false;
  socket.authToken = null;
  socket.userProfile = null;
  socket.topic = null;
  socket.roomId = null;

  socket.on('pong', heartbeat);

  registerAuthenticatedSocket(
    socket,
    request,
    request.authToken,
    request.mockUser,
  );

  socket.on('message', (data) => {
    const message = safeParseMessage(data);
    if (!message) {
      sendWsMessage(socket, 'error', {
        topic: CHAT_TOPIC,
        message: '消息必须是合法的 JSON',
        timestamp: now(),
      });
      return;
    }

    switch (message.type) {
      case 'chat':
        handleChat(socket, message);
        break;
      case 'ack':
        handleAck(socket, message);
        break;
      default:
        if (isWebRtcMessageType(message.type)) {
          webRtcSignalingService.handleMessage(socket, message);
          break;
        }
        sendWsMessage(socket, 'error', {
          topic: CHAT_TOPIC,
          message: `不支持的消息类型: ${message.type}`,
          timestamp: now(),
        });
        break;
    }
  });

  socket.on('close', () => {
    webRtcSignalingService.handleSocketClosed(socket);
    unregisterSocket(socket);
    console.log(`[${now()}] [WS] client disconnected`);
  });

  socket.on('error', (error) => {
    webRtcSignalingService.handleSocketClosed(socket);
    unregisterSocket(socket);
    console.error(`[${now()}] [WS] socket error:`, error.message);
  });
});

wsHttpServer.on('upgrade', (request, socket, head) => {
  try {
    const requestUrl = new URL(
      request.url ?? '/',
      `http://${request.headers.host ?? '127.0.0.1:${WS_PORT}'}`,
    );
    const token = requestUrl.searchParams.get('token')?.trim() ?? '';
    const mockUser = getMockUserByToken(token);

    if (!token || !isSupportedToken(token) || !mockUser) {
      socket.write('HTTP/1.1 401 Unauthorized\r\nConnection: close\r\n\r\n');
      socket.destroy();
      console.warn(
        `[${now()}] [WS] rejected upgrade for invalid token from ${request.socket.remoteAddress}`,
      );
      return;
    }

    request.authToken = token;
    request.mockUser = mockUser;

    wsServer.handleUpgrade(request, socket, head, (webSocket) => {
      wsServer.emit('connection', webSocket, request);
    });
  } catch (error) {
    socket.write('HTTP/1.1 400 Bad Request\r\nConnection: close\r\n\r\n');
    socket.destroy();
    console.error(`[${now()}] [WS] upgrade failed:`, error.message);
  }
});

wsHttpServer.listen(WS_PORT, '0.0.0.0', () => {
  console.log(`[${now()}] WebSocket server listening on 0.0.0.0:${WS_PORT}`);
});

const heartbeatTimer = setInterval(() => {
  wsServer.clients.forEach((client) => {
    if (client.isAlive === false) {
      unregisterSocket(client);
      client.terminate();
      return;
    }

    client.isAlive = false;
    client.ping();
  });
}, HEARTBEAT_INTERVAL_MS);

const shutdown = () => {
  console.log(`\n[${now()}] shutting down flutter_socket_webrtc background servers...`);
  clearInterval(heartbeatTimer);
  wsServer.clients.forEach((client) => {
    unregisterSocket(client);
    client.close(1001, 'server shutdown');
  });
  wsServer.close();
  wsHttpServer.close();
  udpServer.close();
  tcpServer.close(() => {
    process.exit(0);
  });
};

process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
