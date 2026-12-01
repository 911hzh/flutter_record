/// ACK 生命周期里的阶段枚举。
///
/// 当前主要抽象两种“确认已到达哪里”的状态：
/// - `serverReceived`: 服务端已经接收到消息
/// - `receiverReceived`: 接收方已经真正收到消息
///
/// 业务层如果只想表达“单勾 / 双勾”这类投递阶段，可以直接依赖这个枚举。
enum AckStage { serverReceived, receiverReceived }

/// `AckStage` 与协议字符串之间的映射工具。
///
/// 主要用于：
/// - 把枚举转成 wire format 里的字符串
/// - 把服务端返回的字符串恢复成前端可读的阶段枚举
extension AckStageX on AckStage {
  String get value {
    switch (this) {
      case AckStage.serverReceived:
        return 'server_received';
      case AckStage.receiverReceived:
        return 'receiver_received';
    }
  }

  static AckStage? fromValue(String? value) {
    switch (value) {
      case 'server_received':
        return AckStage.serverReceived;
      case 'receiver_received':
        return AckStage.receiverReceived;
      default:
        return null;
    }
  }
}
