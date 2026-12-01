import 'package:injectable/injectable.dart';
import 'package:flutter_socket_webrtc/base/model/socket/SocketData.dart';
import 'package:flutter_socket_webrtc/base/socket/SocketTopics.dart';

/// ACK 报文工具类。
///
/// 这个类只关注“收到了一条消息之后应该怎么理解它”，
/// 不负责连接、重试、超时或本地持久化。
///
/// 它的职责很纯粹：
/// - 判断一条消息是不是 ACK
/// - 尝试把 ACK 报文解析成 `SocketAckPayload`
/// - 为普通业务消息组装一条“receiver_received”回执
///
/// 如果你在排查“为什么某条消息会被识别成 ACK / 为什么会自动回 ACK”，
/// 先看这个类最合适。
@lazySingleton
class AckMessageUtil {
  const AckMessageUtil();

  static const String ackType = 'ack';

  /// 判断一条发送消息是否需要进入 ACK 跟踪流程。
  bool shouldTrackACK(SocketData message) {
    if (message.topic.trim().isEmpty || message.type.trim().isEmpty) {
      return false;
    }
    if (isAckMessage(message)) {
      return false;
    }
    return true;
  }

  /// 判断一条入站消息是否是 ACK Topic 上的 ACK 报文。
  bool isAckMessage(SocketData message) {
    return message.topic == socketAckTopic && message.type == ackType;
  }

  /// 如果消息本身是 ACK 报文，则提取出 ACK payload。
  SocketAckPayload? tryParseAckPayload(SocketData message) {
    if (!isAckMessage(message)) {
      return null;
    }
    final SocketAckPayload ackPayload = SocketAckPayload.fromJson(
      message.payload,
    );
    if (ackPayload.localId.trim().isEmpty) {
      return null;
    }
    return ackPayload;
  }

  /// 为一条普通业务消息构造“我已收到”的 ACK 回执消息。
  ///
  /// 如果消息本身已经是 ACK，或者缺少 `localId`，则返回 `null`。
  SocketData? buildReceiverAckMessage(SocketData message) {
    final String localId = message.localId.trim();
    if (localId.isEmpty || isAckMessage(message)) {
      return null;
    }
    return SocketData(
      type: ackType,
      topic: socketAckTopic,
      localId: localId,
      payload: <String, dynamic>{
        'localId': localId,
        'serverId': message.payload['serverId']?.toString() ?? '',
        'timestamp': DateTime.now().millisecondsSinceEpoch,
        'code': 200,
        'errorMsg': '',
        'sourceTopic': message.topic,
      },
    );
  }
}
