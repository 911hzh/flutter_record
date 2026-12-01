# Socket 功能说明

这份文档只负责说明当前 Socket 功能模块的页面结构、协议约定、前后端对应关系以及联调方式。

对应目录：

- Flutter 前端：`.`
- Node 后端：`../flutter_socket_webrtc_server`

## 功能入口

当前 Socket 相关页面已经拆成移动端风格的列表入口加详情页结构：

- `Socket` 列表页：`/socket`
- `Socket 学习页`：`/socket-learning`
- `Socket 配置页`：`/socket-page`
- `Socket 聊天页`：`/socket-chat-page`
- `RTC 视频通话页`：`/rtc-video-call-page`

其中：

- 首页会先进入 `Socket` 列表页
- 左上角全局 `SocketInfo` 按钮始终直接进入 `Socket 配置页`
- 聊天页在未认证时会引导用户前往配置页

## 页面职责

### `lib/pages/socket/SocketHubPage.dart`

Socket 模块总入口页，负责：

- 展示 `Socket 学习`
- 展示 `Socket 配置`
- 展示 `Socket 聊天`
- 以 `ListView` 方式进入各自详情页

### `lib/pages/socket/SocketLearningPage.dart`

Socket 学习页，负责：

- 展示 TCP 基础说明和直接收发示例
- 展示 UDP 基础说明和直接收发示例
- 展示 WebSocket 的协议说明
- 保留学习型示例，不承载业务配置

### `lib/pages/socket/SocketConfigPage.dart`

当前这个文件对应的是 `SocketConfigPage`，它现在是纯配置页，负责：

- 配置 WebSocket URL
- 配置 token 和 topic
- 连接 / 断开 WebSocket
- 发送原始 WebSocket 文本
- 查看连接状态、认证状态、当前地址和日志
- 提供跳转到学习页和聊天页的入口

### `lib/pages/socket/SocketChatPage.dart`

聊天页，负责：

- 展示聊天消息列表
- 展示连接状态、认证状态、当前 token 和 topic
- 发送聊天消息
- 展示离线补发消息和系统提示
- 未认证时引导前往配置页

## 前后端对应关系

### TCP 基础示例

- Flutter 页面：`lib/pages/socket/SocketLearningPage.dart`
- 后端服务：`../flutter_socket_webrtc_server/index.js`
- 对应端口：`9001`

### UDP 基础示例

- Flutter 页面：`lib/pages/socket/SocketLearningPage.dart`
- 后端服务：`../flutter_socket_webrtc_server/index.js`
- 对应端口：`9002`

### WebSocket 配置与聊天

- Flutter 配置页：`lib/pages/socket/SocketConfigPage.dart`
- Flutter 聊天页：`lib/pages/socket/SocketChatPage.dart`
- Flutter 聊天页 Bloc：`lib/pages/socket/SocketChatBloc.dart`
- Flutter 配置页 Bloc：`lib/pages/socket/SocketConfigBloc.dart`
- Flutter 聊天业务会话：`lib/pages/socket/SocketChatSession.dart`
- Flutter 聊天模型定义：`lib/base/model/socket/SocketChatModels.dart`
- Flutter RTC 视频通话页：`lib/pages/ChatVideoPage/RTCVideoCallPage.dart`
- Flutter RTC 视频功能 Store：`lib/pages/ChatVideoPage/RTCVideoCallSessionStore.dart`
- Flutter RTC 模型定义：`lib/base/model/socket/RTCVideoCallModels.dart`
- Flutter RTC 信令模型：`lib/base/model/socket/RTCVideoCallEnvelope.dart`
- Flutter 全局 Socket Store：`lib/base/store/SocketConnectStore.dart`
- Flutter 底层连接抽象：`lib/base/socket/SocketProtocol.dart`
- Flutter WebSocket 实现：`lib/base/socket/WebSocketImpl.dart`
- Flutter Socket 数据模型：`lib/base/model/socket/*`
- Flutter 依赖注入配置：`lib/base/di/*`
- Flutter 全局悬浮入口：`lib/common/SocketOverlayHost.dart`
- 后端聊天协议定义：`../flutter_socket_webrtc_server/chat-protocol.js`
- 后端聊天服务实现：`../flutter_socket_webrtc_server/index.js`

## 当前聊天协议定义

### 连接方式

当前聊天实现使用的是标准 WebSocket，不是 Socket.IO。

依据如下：

- Flutter 端底层实现文件是 `lib/base/socket/WebSocketImpl.dart`
- Flutter 端连接库使用的是 `web_socket_channel`
- Node 端服务使用的是 `ws` 的 `WebSocketServer`

因此当前前后端协议是一致的，都是标准 WebSocket。

### Topic

当前聊天业务 topic 固定为：

`/chat`

当前实现里：

- `chat`、`chat_ack`、`system`、`error` 等业务消息统一要求 `topic = /chat`

### Token

当前服务端只允许两个 token 认证成功：

- `iOS_TOKEN`
- `WEB_TOKEN`

### 认证阶段

当前认证发生在 WebSocket 握手阶段。

现在的流程是：

1. 用户先在 `Socket 配置页` 选择或输入 token
2. 点击连接时，前端将 token 追加到 URL query，例如 `ws://127.0.0.1:8082?token=WEB_TOKEN`
3. Node `ws` 服务在 HTTP `upgrade` 阶段解析 query 参数并校验 token
4. token 合法才允许升级为 WebSocket 连接
5. 连接建立成功就表示当前连接已经完成鉴权

当前不再存在“连接成功后再额外发送 `auth` 消息”的第二段认证流程。

### 消息路由规则

当前后端按 `roomId` 做房间维度的消息路由：

- 客户端只要建立连接成功，就表示当前 token 已完成鉴权
- 不需要再发送 `room_enter`
- 前端发送 `chat` 时需要带上 `roomId`
- 服务端会把消息投递给当前 `roomId` 下的其他在线成员
- 接收方在线时，`chat` 会直接投递，并返回 `chat_ack = receiver_received`
- 接收方离线时，消息会进入离线暂存，并返回 `chat_ack = server_received`
- 接收方后续重新连接成功后，服务端会自动补发离线消息

### WebSocket 应用层消息格式

#### 1. 建立连接

客户端通过携带 query 参数的 URL 建立连接：

```text
ws://127.0.0.1:8082?token=WEB_TOKEN
```

服务端在握手成功后，会主动下发一条 `system` 消息说明当前连接已完成鉴权：

```json
{
  "type": "system",
  "topic": "/chat",
  "message": "WebSocket 已连接，当前用户为 Web User，token 为 WEB_TOKEN",
  "timestamp": "2026-04-24T08:19:50.950Z"
}
```

#### 2. 发送聊天消息

客户端发送：

```json
{
  "type": "chat",
  "topic": "/chat",
  "token": "iOS_TOKEN",
  "roomId": "0001",
  "data": {
    "content": "hello from ios"
  }
}
```

服务端转发给另一端：

```json
{
  "type": "chat",
  "topic": "/chat",
  "roomId": "0001",
  "from": "iOS_TOKEN",
  "to": "WEB_TOKEN",
  "content": "hello from ios",
  "data": {
    "content": "hello from ios"
  },
  "timestamp": "2026-04-23T08:19:50.952Z"
}
```

如果是离线补发消息，消息体里还会带：

```json
{
  "offlineDelivery": true,
  "deliveredAt": "2026-04-23T08:21:30.952Z"
}
```

#### 3. 系统消息

服务端还会发送 `system` 类型消息，例如：

- WebSocket 已连接，当前 token 已完成鉴权
- 同 token 在另一端重新登录，旧连接被挤下线
- 已补发离线消息

#### 4. 错误消息

服务端使用 `error` 类型返回业务错误，例如：

- 消息内容为空
- 当前 `roomId` 没有可投递的接收方
- 非法业务消息类型
- 不支持的消息类型

## RTC 视频通话信令流程

当前实时视频能力使用：

- `WebSocket` 负责信令传输
- `WebRTC` 负责媒体协商与音视频传输
- Flutter 功能 Store 实现位于 `lib/pages/ChatVideoPage/RTCVideoCallSessionStore.dart`
- RTC 消息类型定义位于 `lib/base/model/socket/RTCVideoCallModels.dart`

其中 RTC 信令 topic 固定为：

```text
/webrtc
```

### 信令类型

当前前端会处理以下 RTC 信令类型：

- `call_invite`
- `call_accept`
- `call_reject`
- `call_cancel`
- `call_hangup`
- `call_busy`
- `call_timeout`
- `call_state`
- `webrtc_offer`
- `webrtc_answer`
- `webrtc_ice_candidate`

### 基本流程

#### 1. 主叫发起视频邀请

用户在聊天页点击视频入口后，前端会从当前聊天会话中取出 `roomId`，然后发送：

```json
{
  "topic": "/webrtc",
  "type": "call_invite",
  "payload": {
    "roomId": "0001",
    "mediaType": "video"
  }
}
```

这一阶段主叫侧只进入“呼叫中”状态，还不会立即创建 Offer。

#### 2. 被叫收到来电并选择接听或取消

接收方收到 `call_invite` 后：

- `SocketOverlayHost` 会弹出全局来电 Overlay
- `RTCVideoCallSessionStore` 把状态切到 `incoming`
- 用户可以选择 `接听` 或 `取消`

如果用户拒绝，会发送：

```json
{
  "topic": "/webrtc",
  "type": "call_reject",
  "payload": {
    "sessionId": "<sessionId>"
  }
}
```

#### 3. 被叫接听

当接收方点击接听时，前端会：

1. 初始化本地渲染器
2. 申请本地摄像头 / 麦克风
3. 创建 `RTCPeerConnection`
4. 发送 `call_accept`

```json
{
  "topic": "/webrtc",
  "type": "call_accept",
  "payload": {
    "sessionId": "<sessionId>"
  }
}
```

#### 4. 主叫创建 Offer

主叫收到 `call_accept` 后：

1. 初始化本地媒体
2. 创建 `RTCPeerConnection`
3. 生成 SDP Offer
4. 发送 `webrtc_offer`

```json
{
  "topic": "/webrtc",
  "type": "webrtc_offer",
  "payload": {
    "sessionId": "<sessionId>",
    "to": "<peerToken>",
    "sdp": "<offer sdp>"
  }
}
```

#### 5. 被叫返回 Answer

被叫收到 `webrtc_offer` 后，会：

1. 设置远端 Offer
2. 创建本地 Answer
3. 设置本地 Description
4. 发送 `webrtc_answer`

```json
{
  "topic": "/webrtc",
  "type": "webrtc_answer",
  "payload": {
    "sessionId": "<sessionId>",
    "to": "<peerToken>",
    "sdp": "<answer sdp>"
  }
}
```

#### 6. 双方交换 ICE Candidate

在 `RTCPeerConnection` 建立过程中，双方都会持续发送 ICE candidate：

```json
{
  "topic": "/webrtc",
  "type": "webrtc_ice_candidate",
  "payload": {
    "sessionId": "<sessionId>",
    "to": "<peerToken>",
    "candidate": "<candidate>",
    "sdpMid": "0",
    "sdpMLineIndex": 0
  }
}
```

当前前端会在 `_ensurePeerConnection()` 中监听本地 candidate，并在 `_onRemoteIceCandidate()` 中把远端 candidate 加回连接。

#### 7. 连接建立完成

当满足以下任一条件时，前端会将通话状态切到 `connected`：

- 收到远端视频轨 `onTrack`
- `RTCPeerConnectionState` 进入 `connected`
- 主叫完成 Answer 应用后进入稳定状态

UI 上会表现为：

- 远端视频全屏显示
- 本地视频显示在右上角小窗
- 底部展示麦克风、摄像头、切换摄像头、挂断按钮

### 中断与结束流程

#### 主叫取消未接通呼叫

主叫在对端尚未接听前点击取消，会发送：

```json
{
  "topic": "/webrtc",
  "type": "call_cancel",
  "payload": {
    "sessionId": "<sessionId>"
  }
}
```

#### 任意一方挂断已建立通话

进入通话后任意一方点击挂断，会发送：

```json
{
  "topic": "/webrtc",
  "type": "call_hangup",
  "payload": {
    "sessionId": "<sessionId>"
  }
}
```

#### 其他状态消息

后端还可能推送：

- `call_busy`
- `call_timeout`
- `call_state`

前端会根据这些消息更新状态文案，并在必要时重置当前通话资源。

### 和当前实现对应的关键点

- 发起视频通话时，前端依据聊天会话的 `currentRoomId` 发送邀请
- 来电先通过全局 Overlay 呈现，而不是直接进入通话页
- 只有接听后才真正申请媒体权限并创建 `PeerConnection`
- 当前使用的是 STUN：`stun:stun.l.google.com:19302`
- 如果后续要支持更稳定的弱网 / NAT 场景，还需要补充 TURN

## Flutter 关键文件说明

### `lib/main.dart`

Flutter 项目入口，负责：

- 初始化 `get_it + injectable` 依赖注入
- 启动全局 `SocketConnectStore`
- 启动 `SubscribeSocket`
- 挂载整个 `MaterialApp.router`
- 通过 `SocketOverlayHost` 在页面左上角提供全局 `SocketInfo` 入口

### `lib/router/AppRoutes.dart`

统一维护 Socket 相关路由常量，负责：

- 首页路径
- Socket 列表页路径
- Socket 学习页路径
- Socket 配置页路径
- Socket 聊天页路径
- RTC 视频通话页路径

### `lib/router/AppRouter.dart`

项目路由配置，负责：

- 首页 `/`
- Socket 列表页 `/socket`
- Socket 学习页 `/socket-learning`
- Socket 配置页 `/socket-page`
- Socket 聊天页 `/socket-chat-page`
- RTC 视频通话页 `/rtc-video-call-page`

### `lib/pages/home/HomeListPage.dart`

首页入口列表，负责：

- 展示 `Socket` 功能入口
- 从首页进入 Socket 列表页

### `lib/pages/socket/SocketChatBloc.dart`

聊天页 Bloc，负责：

- 监听 `SocketChatSession` 的状态变化
- 响应页面层的发送消息事件
- 响应切换 `roomId` 事件
- 将业务会话状态转换成页面可消费的 Bloc state

### `lib/pages/socket/SocketChatSession.dart`

聊天业务会话层，负责：

- 基于全局 `SocketConnectStore` 维护聊天业务状态
- 通过 `EventBus + SubscribeSocket` 接收全局 socket 事件
- 处理 `chat`、`chat_ack`、`system`、`error`
- 维护聊天消息列表
- 维护聊天业务日志
- 向多个页面 Bloc 广播统一的聊天会话状态

### `lib/base/model/socket/SocketChatModels.dart`

聊天模型定义文件，负责：

- 定义默认 topic `/chat`
- 定义默认 roomId `0001`
- 定义默认 token `iOS_TOKEN / WEB_TOKEN`
- 定义支持的消息类型
- 定义聊天消息 JSON 结构
- 定义聊天消息列表模型
- 定义离线补发消息字段

### `lib/pages/ChatVideoPage/RTCVideoCallSessionStore.dart`

RTC 视频通话功能 Store，负责：

- 监听 `/webrtc` topic 的信令消息
- 管理本地媒体流和 `RTCPeerConnection`
- 处理来电、接听、取消、挂断以及 Offer / Answer / ICE
- 向页面层广播统一的视频通话状态

### `lib/base/model/socket/RTCVideoCallModels.dart`

RTC 视频通话模型定义文件，负责：

- 定义 `/webrtc` topic
- 定义视频通话消息类型
- 定义通话阶段枚举

### `lib/base/model/socket/RTCVideoCallEnvelope.dart`

RTC 视频通话信令模型，负责：

- 解析服务端推送的 RTC 信令
- 承载 sessionId、roomId、SDP、ICE candidate 等字段

### `lib/pages/socket/SocketConfigBloc.dart`

配置页 Bloc，负责：

- 监听 `SocketConnectStore` 的连接状态
- 监听 `SocketChatSession` 的聊天业务状态
- 驱动配置页里的连接、断开和原始消息发送

### `lib/base/store/SocketConnectStore.dart`

全局默认 Socket 管理入口，负责：

- 建立和断开 WebSocket 连接
- 连接前将当前 token 追加到 WebSocket URL query
- 以“连接成功即鉴权成功”的方式维护连接状态
- 维护连接状态和认证阶段
- 对外暴露原始消息流
- 维护基础连接日志

### `lib/base/store/SubscribeSocket.dart`

全局订阅转发层，负责：

- 监听 `SocketConnectStore.messages`
- 将收到的 socket 报文转为统一事件
- 转发到全局 `EventBus`

### `lib/base/cutil/Event.dart`

全局事件总线，负责：

- 广播 socket 业务事件
- 供页面会话层按类型监听

### `lib/base/msg/SocketMsg.dart`

Socket 事件消息模型，负责：

- 统一承载 `topic`
- 统一承载 `type / roomId / payload`
- 作为 `EventBus` 的消息体

### `lib/base/model/socket`

Socket 数据模型目录，负责：

- `SocketConnectConfig`
- `SocketConnectState`
- `SocketTopicEnvelope`
- `SocketChatModels`
- `RTCVideoCallModels`
- `RTCVideoCallEnvelope`

这些模型统一通过 `json_serializable` 生成序列化代码。

### `lib/base/di`

依赖注入配置目录，负责：

- `injection.dart` 中初始化 `GetIt`
- `injection.config.dart` 中维护 `injectable` 生成的注册代码

### `lib/common/SocketOverlayHost.dart`

全局悬浮入口容器，负责：

- 在页面左上角展示 `SocketInfo` 按钮
- 根据当前连接状态显示按钮文案
- 点击后跳转到 `Socket 配置页`
- 在配置页展示返回上一级按钮
- 在接收方收到来电时展示全局 Overlay 弹层

## 后端目录文件说明

当前 `flutter_socket_webrtc_server` 目录里和联调直接相关的文件如下。

### `../flutter_socket_webrtc_server/index.js`

这是 Node 服务主入口，也是当前聊天服务核心实现文件。

它负责：

- 启动 TCP 服务 `9001`
- 启动 UDP 服务 `9002`
- 启动 WebSocket 服务 `8082`
- 在 HTTP `upgrade` 阶段校验 URL query 中的 token
- 维护已认证客户端映射
- 按 `roomId` 路由聊天消息
- 缓存离线消息并在接收方重新连接后自动补发
- 返回 `system`、`error`、`chat`、`chat_ack` 消息
- 通过 ping/pong 做心跳检测
- 分发 WebRTC 信令到独立的 `webrtc` 服务模块

### `../flutter_socket_webrtc_server/chat-protocol.js`

这是后端聊天协议定义文件，负责：

- 定义默认 topic `/chat`
- 定义 `iOS_TOKEN` 和 `WEB_TOKEN`
- 提供 JSON 消息解析工具
- 提供统一 WebSocket 文本消息封装工具

### `../flutter_socket_webrtc_server/package.json`

Node 项目配置文件，负责声明：

- 项目名称和入口文件
- 运行模式为 `commonjs`
- 依赖 `ws`
- 启动脚本

当前可用脚本：

- `npm run start`
- `npm run stop`
- `npm run dev`

## 启动与联调方式

### 1. 启动后端

```bash
# 从仓库根目录运行
cd flutter_socket_webrtc/flutter_socket_webrtc_server
npm install
npm run start
```

### 2. 启动 Flutter

```bash
# 从仓库根目录运行
cd flutter_socket_webrtc/flutter_socket_webrtc_client
flutter run
```

### 3. 双端聊天测试

建议同时启动两个 Flutter 客户端：

- Web / 桌面客户端：token 使用 `WEB_TOKEN`
- iOS 客户端：token 使用 `iOS_TOKEN`

两边都连接到：

- Web / 桌面 / iOS 模拟器：`ws://127.0.0.1:8082?token=WEB_TOKEN`
- Android 模拟器：`ws://10.0.2.2:8082?token=WEB_TOKEN`

然后：

1. 两端都先进入 `Socket 配置页`
2. 输入各自 token
3. 点击连接，确认连接成功即表示 token 鉴权成功
4. 再进入 `Socket 聊天页`
5. 任一端发送消息，服务端会按 token 映射转发给另一端

## 已完成的验证

迁移后需要确认以下流程：

- `iOS_TOKEN` 认证成功
- `WEB_TOKEN` 认证成功
- 非法 token 会在连接阶段被拒绝
- 在线时消息能收到 `对方已收`
- 离线时消息能收到 `服务端已收`
- 接收方重新连接后能收到离线补发消息

## 相关实现依据

本次实现依赖的能力来源包括：

- Dart `WebSocket` 官方文档
- `web_socket_channel` 官方文档
- `WebSocketChannel` API 文档
- Node `ws` 官方 README

如果后面要新增真正的 `SocketIoImpl`，那么后端也必须同步改成 Socket.IO 服务端；当前这套实现仍然是标准 WebSocket，不和 Socket.IO 互通。
