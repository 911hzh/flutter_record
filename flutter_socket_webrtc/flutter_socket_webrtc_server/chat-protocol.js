const CHAT_TOPIC = '/chat';
const ACK_TOPIC = '/ack';
const DEFAULT_CHAT_ROOM_ID = '0001';
const IOS_TOKEN = 'iOS_TOKEN';
const WEB_TOKEN = 'WEB_TOKEN';
const DESKTOP_TOKEN = 'DESKTOP_TOKEN';

const MOCK_USER_DB = Object.freeze({
  [IOS_TOKEN]: Object.freeze({
    id: 1,
    name: 'iOS Demo User',
    platform: 'ios',
    token: IOS_TOKEN,
  }),
  [WEB_TOKEN]: Object.freeze({
    id: 2,
    name: 'Web Demo User',
    platform: 'web',
    token: WEB_TOKEN,
  }),
  [DESKTOP_TOKEN]: Object.freeze({
    id: 3,
    name: 'Desktop Demo User',
    platform: 'desktop',
    token: DESKTOP_TOKEN,
  }),
});

const SUPPORTED_TOKENS = new Set(Object.keys(MOCK_USER_DB));

const PEER_TOKEN_MAP = Object.freeze({
  [IOS_TOKEN]: WEB_TOKEN,
  [WEB_TOKEN]: IOS_TOKEN,
});

function safeParseMessage(rawData) {
  try {
    return JSON.parse(rawData.toString('utf8'));
  } catch (error) {
    return null;
  }
}

function toWireMessage(message = {}) {
  return JSON.stringify(message);
}

function isSupportedToken(token) {
  return SUPPORTED_TOKENS.has(token);
}

function getPeerToken(token) {
  return PEER_TOKEN_MAP[token] ?? null;
}

function getMockUserByToken(token) {
  return MOCK_USER_DB[token] ?? null;
}

module.exports = {
  CHAT_TOPIC,
  ACK_TOPIC,
  DEFAULT_CHAT_ROOM_ID,
  IOS_TOKEN,
  WEB_TOKEN,
  DESKTOP_TOKEN,
  MOCK_USER_DB,
  SUPPORTED_TOKENS,
  safeParseMessage,
  toWireMessage,
  isSupportedToken,
  getPeerToken,
  getMockUserByToken,
};
