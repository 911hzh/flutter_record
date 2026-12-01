# flutter_socket_webrtc_server

这是 `flutter_socket_webrtc` 的独立后端服务目录，对应项目：

- Flutter 前端：`../flutter_socket_webrtc_client`
- Node 后端：当前目录

## 服务能力

- TCP: `9001`
- UDP: `9002`
- WebSocket: `8082`

聊天协议使用标准 WebSocket，默认 topic 为 `/chat`，只允许：

- `iOS_TOKEN`
- `WEB_TOKEN`

## 启动

```bash
# 从仓库根目录运行
cd flutter_socket_webrtc/flutter_socket_webrtc_server
npm install
npm run start
```

停止：

```bash
npm run stop
```

前台开发模式：

```bash
npm run dev
```

## 关键文件

- `index.js`：服务主入口
- `chat-protocol.js`：聊天协议与工具函数
- `ACKMockREADME.md`：ACK 延迟 / 丢 ACK 的 mock 测试说明
- `scripts/start.sh`：后台启动脚本
- `scripts/stop.sh`：停止脚本
