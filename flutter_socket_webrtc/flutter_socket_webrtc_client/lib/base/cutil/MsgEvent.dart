import "package:flutter_socket_webrtc/base/cutil/Function.dart";

import "Codable.dart";
import "Msg.dart";

/*
《代码文档》
MsgHandler 是一个抽象类，用于表示一个消息处理者。
*/
abstract class MsgHandler {
  Future<Codable> execute(Msg msg) async {
    throw UnimplementedError();
  }
}

/*
《代码文档》
ImplMsgHandler 是一个类，用于实现消息处理者。
*/
class ImplMsgHandler extends MsgHandler {
  final Future<Codable> Function(Msg) _handler;

  ImplMsgHandler(this._handler);

  @override
  Future<Codable> execute(Msg msg) async {
    return _handler(msg);
  }
}

/*
《代码文档》
MsgEvent 是一个类，用于管理消息的订阅和发布。
*/
class MsgEvent {
  final Map<String, MsgHandler> _subscriptions = {};

  void on(dynamic msgType, MsgHandler handler) {
    var name = naming(msgType);
    _subscriptions[name] = handler;
  }

  void off(dynamic msgType) {
    var name = naming(msgType);
    _subscriptions.remove(name);
  }

  Future<Codable> emit(Msg msg) async {
    var name = naming(msg);
    var handler = _subscriptions[name];
    if (handler == null) {
      throw Exception("No handler for $name");
    }

    var result = await handler.execute(msg);
    return result;
  }

  dispose() {
    _subscriptions.clear();
  }
}
