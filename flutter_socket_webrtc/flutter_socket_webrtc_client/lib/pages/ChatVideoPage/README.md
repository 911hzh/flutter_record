# ChatVideoPage

这个目录集中放置 RTC / 视频通话模块相关的前端代码，避免页面、会话层和来电视图散落在不同位置。

## 文件说明

- `RTCVideoCallPage.dart`
  - 视频通话主页面。
  - 负责渲染通话 UI，包括远端大画面、本地右上角小窗、顶部状态栏、底部控制按钮和调试日志弹层。

- `RTCVideoPreviewPage.dart`
  - WebRTC 本地预览页面。
  - 不依赖 Socket 和房间信令，只用于验证 `flutter_webrtc` 是否能正常采集并渲染本地视频。

- `RTCVideoCallSessionStore.dart`
  - RTC 全局功能 store。
  - 负责处理 WebRTC 本地媒体、`RTCPeerConnection`、offer/answer/ICE、通话状态流转，以及通过 Socket 收发视频信令。

- `lib/base/model/socket/RTCVideoCallModels.dart`
  - 视频通话相关模型定义。
  - 包含信令 topic、消息类型枚举和通话阶段枚举。

- `lib/base/model/socket/RTCVideoCallEnvelope.dart`
  - 视频通话的数据模型。
  - 负责服务端消息体的解析与序列化，属于协议收发模型，因此放到 `model` 目录。

- `IncomingVideoCallOverlay.dart`
  - 来电弹层视图。
  - 由全局 `SocketOverlayHost` 使用，在接收方收到来电时显示“接听 / 取消”的自定义 Overlay 卡片。

- `blogs/`
  - CSDN 博客草稿目录。
  - 当前已包含第一篇 `01_flutter_webrtc_快速入门.md`，发布标题建议为《Flutter WebRTC 入门实战：5 步实现本地视频预览，搞懂 getUserMedia、RTCVideoRenderer、RTCVideoView》。
  - 当前已包含第二篇 `02_WebSocket_与_WebRTC_实战解析_为什么视频通话不直接用_WebSocket_传图片.md`，发布标题建议为《Flutter 视频通话为什么不用 WebSocket 传图片？一文讲清 WebSocket、WebRTC、信令、Offer、Answer 和媒体传输》。
  - 当前已包含第三篇 `03_Flutter_WebRTC_iOS_原理解析_Texture_纹理_视频采集_与_渲染链路.md`，发布标题建议为《Flutter WebRTC iOS 原理解析：从 getUserMedia 到 Texture，讲清视频采集、纹理渲染与远端通话链路》。

## 路由与入口

- 页面路由常量：`lib/router/AppRoutes.dart` 中的 `rtcVideoCallRoutePath`
- 本地预览路由常量：`lib/router/AppRoutes.dart` 中的 `rtcVideoPreviewRoutePath`
- 页面注册：`lib/router/AppRouter.dart`
- Socket 功能入口：`lib/pages/socket/SocketHubPage.dart`
- 聊天页入口：`lib/pages/socket/SocketChatPage.dart`
- 全局来电弹层入口：`lib/common/SocketOverlayHost.dart`

## 依赖关系

- `SocketOverlayHost` 依赖 `IncomingVideoCallOverlay.dart` 和 `RTCVideoCallSessionStore.dart`
- `RTCVideoCallPage.dart` 依赖 `RTCVideoCallSessionStore.dart`
- `RTCVideoPreviewPage.dart` 依赖 `flutter_webrtc`
- `RTCVideoCallSessionStore.dart` 依赖 `RTCVideoCallModels.dart` 和 `RTCVideoCallEnvelope.dart`

## 设计目的

这样拆分后，目录职责会更清晰：

- 页面展示在一个目录里统一查看
- RTC 协议和会话逻辑与普通聊天逻辑分开
- 后续如果继续加铃声、小窗拖拽、通话计时、TURN 配置，也可以继续放在这个目录中维护
