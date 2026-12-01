# ACK Mock 测试说明

这份文档用于说明如何在 `flutter_socket_webrtc_server` 中模拟 ACK 延迟和 ACK 丢失，便于验证 Flutter 前端的 ACK 超时、重试和补发逻辑。

## 目标

当前前端 ACK 关键参数为：

- `resendInterval = 5s`
- `ackTimeout = 12s`

因此你可以通过后端 mock 出以下场景：

- 慢 ACK，但不触发重试
- ACK 延迟到足以触发至少一次重试
- 前 N 次 ACK 丢失，重试后才成功
- 一直不返回 ACK，直到客户端超时失败

## 后端支持的 mock 字段

在发送给后端的 socket 消息 `payload` 顶层增加 `mockAck`：

```json
{
  "type": "chat",
  "topic": "/chat",
  "localId": "local_123",
  "payload": {
    "roomId": "0001",
    "data": {
      "content": "hello"
    },
    "mockAck": {
      "serverDelayMs": 8000,
      "receiverDelayMs": 0,
      "dropServerAckCount": 0,
      "dropReceiverAckCount": 0
    }
  }
}
```

支持字段如下：

- `serverDelayMs`
  - 延迟服务端返回 `server_received`
- `receiverDelayMs`
  - 延迟服务端转发 `receiver_received`
- `dropServerAckCount`
  - 丢弃前 N 次 `server_received`
- `dropReceiverAckCount`
  - 丢弃前 N 次 `receiver_received`

这些字段都是非负整数，单位是毫秒。

## 推荐测试场景

### 1. 慢 ACK，不重试

```json
{
  "mockAck": {
    "serverDelayMs": 3000
  }
}
```

预期：

- 前端发送后等待约 3 秒
- 收到 `server_received`
- 不触发重试

### 2. 延迟 ACK，触发一次重试后成功

```json
{
  "mockAck": {
    "serverDelayMs": 8000
  }
}
```

预期：

- 第 0 秒首发
- 第 5 秒左右触发第一次重试
- 第 8 秒左右收到 `server_received`
- 最终发送成功

这是最适合验证 ACK 重试链路的场景。

### 3. 丢掉第一次 ACK，第二次重试后成功

```json
{
  "mockAck": {
    "dropServerAckCount": 1
  }
}
```

预期：

- 首次 `server_received` 被丢弃
- 客户端超过 5 秒后重发
- 第二次请求对应的 ACK 会正常返回

### 4. 模拟接收方 ACK 很慢

```json
{
  "mockAck": {
    "receiverDelayMs": 8000
  }
}
```

预期：

- 发送方先正常收到 `server_received`
- 接收方收到消息后，`receiver_received` 会延迟约 8 秒返回

### 5. 模拟 ACK 一直丢失直到超时

```json
{
  "mockAck": {
    "dropServerAckCount": 999
  }
}
```

预期：

- 客户端一直重试
- 直到超过 `ackTimeout`
- 前端最终报 `ACK 超时`

## 日志表现

后端会输出 ACK mock 日志：

- `"[WS][ACK-MOCK] delay ack ..."`
- `"[WS][ACK-MOCK] drop ack ..."`

你可以通过这些日志确认：

- 当前是哪种 ACK 被 mock
- 是否真的发生了 delay
- 是否真的发生了 drop

## 注意事项

### 1. 当前后端没有做 `localId` 幂等去重

如果你故意让 ACK 延迟到触发客户端重试，那么同一条消息可能被后端重复处理，并再次转发给接收方。

也就是说：

- 现在更适合验证“客户端 ACK 是否会重试”
- 还不适合验证“服务端是否已经做到完全幂等”

如果后续你要验证完整可靠消息链路，建议服务端再补一层基于 `localId` 的去重处理。

### 2. mock 字段建议只用于测试环境

`mockAck` 只是联调用的调试能力，不建议在正式协议中长期保留。

## 启动方式

```bash
# 从仓库根目录运行
cd flutter_socket_webrtc/flutter_socket_webrtc_server
npm install
npm run dev
```

## 建议的第一组验证

最推荐先用这组：

```json
{
  "mockAck": {
    "serverDelayMs": 8000
  }
}
```

原因：

- 一定比 `5s` 重试间隔长
- 又不会超过 `12s` 超时阈值
- 最容易观察到“重试发生了，但最终成功”
