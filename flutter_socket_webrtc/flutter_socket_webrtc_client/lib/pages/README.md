# pages 目录说明

这个文档用于说明 `lib/pages/` 目录下各个页面模块的职责，以及主要文件分别负责什么。

## 目录职责

`lib/pages/` 下面放页面级功能模块。

通常一个页面目录下会包含：

- 页面 Widget
- 对应页面的 `bloc`
- 页面私有的协议、会话层或状态封装

当前目录下主要有三个页面模块：

- `lib/pages/home`
- `lib/pages/socket`
- `lib/pages/ChatVideoPage`

## home

### `lib/pages/home/HomeListPage.dart`

首页入口页，负责：

- 展示应用功能入口列表
- 提供进入 `Socket` 模块的入口
- 作为整个 Demo 的首页导航页

## socket

`lib/pages/socket` 负责当前 Socket 功能模块的页面、页面状态管理以及业务协议封装。

它依赖的基础设施目录已经整理到：

- `lib/base/store`
- `lib/base/model`
- `lib/base/socket`
- `lib/base/di`

### `lib/pages/socket/SocketHubPage.dart`

Socket 模块总入口页，负责：

- 展示 `Socket 学习`
- 展示 `Socket 配置`
- 展示 `Socket 聊天`
- 以 `ListView` 形式进入各个详情页

### `lib/pages/socket/SocketLearningPage.dart`

Socket 学习页，负责：

- 展示 TCP 基础说明和示例
- 展示 UDP 基础说明和示例
- 展示 WebSocket 的协议说明
- 承载学习型演示内容，不负责业务配置

### `lib/pages/socket/SocketConfigPage.dart`

Socket 配置页，负责：

- 配置 WebSocket URL
- 配置 token 和业务 topic
- 发起连接与断开连接
- 发送原始 WebSocket 消息
- 展示连接状态、认证状态和日志

### `lib/pages/socket/SocketChatPage.dart`

Socket 聊天页，负责：

- 展示聊天消息列表
- 切换当前 `roomId`
- 发送聊天消息
- 展示连接状态、认证状态、当前 token、topic、roomId
- 在未认证时引导前往配置页

### `lib/pages/socket/SocketChatBloc.dart`

聊天页对应的 Bloc，负责：

- 监听 `SocketChatSession`
- 响应聊天页的发送消息事件
- 响应切换 `roomId` 事件
- 将业务会话状态转换为页面可消费状态

### `lib/pages/socket/SocketConfigBloc.dart`

配置页对应的 Bloc，负责：

- 监听 `SocketConnectStore` 的连接状态
- 监听 `SocketChatSession` 的聊天业务状态
- 驱动配置页里的连接、断开和原始消息发送

### `lib/pages/socket/SocketChatSession.dart`

聊天业务会话层，负责：

- 基于通用连接层维护聊天业务状态
- 通过 `EventBus + SubscribeSocket` 监听全局 Socket 消息
- 处理 `chat`、`chat_ack`、`system`、`error`
- 维护聊天消息列表和业务日志
- 向页面层广播统一会话状态

### `lib/base/model/socket/SocketChatModels.dart`

聊天相关模型定义，负责：

- 定义默认 topic
- 定义默认 roomId
- 定义默认 token
- 定义消息类型
- 定义聊天消息结构
- 定义离线补发相关字段

## ChatVideoPage

`lib/pages/ChatVideoPage` 负责实时音视频通话相关的页面和会话层封装。

### `lib/pages/ChatVideoPage/RTCVideoCallPage.dart`

RTC 视频通话主页面，负责：

- 展示远端视频全屏画面
- 展示本地预览小窗
- 展示通话状态和控制按钮
- 承载调试日志弹层

### `lib/pages/ChatVideoPage/RTCVideoCallBloc.dart`

视频通话页对应的 Bloc，负责：

- 监听 `RTCVideoCallSessionStore`
- 将页面操作转发给会话层
- 让页面以 Bloc 方式消费 RTC 会话状态

### `lib/pages/ChatVideoPage/RTCVideoCallSessionStore.dart`

RTC 全局功能 store，负责：

- 监听全局 Socket 消息中的 WebRTC 信令
- 管理本地媒体流和 `RTCPeerConnection`
- 处理来电、接听、取消、挂断和 ICE / SDP 交换
- 向页面层和全局浮层广播统一的视频通话状态

### `lib/base/model/socket/RTCVideoCallModels.dart`

RTC 视频通话相关模型定义，负责：

- 定义信令 topic
- 定义消息类型枚举
- 定义通话阶段枚举

### `lib/base/model/socket/RTCVideoCallEnvelope.dart`

RTC 视频通话信令消息模型，负责：

- 解析服务端推送的来电 / 接听 / Offer / Answer / ICE 消息
- 统一承载 RTC 通话过程中的结构化字段

## 补充说明

如果后续继续新增页面模块，建议也按同样方式组织：

- 一个目录承载一个页面模块
- 页面、`bloc`、页面私有状态封装放在同一模块目录下
- 纯基础能力放到 `lib/base`
- 数据模型放到 `lib/base/model`
- 全局 store 放到 `lib/base/store`
- 通用组件放到 `lib/common`
