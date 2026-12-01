import "package:flutter_socket_webrtc/base/cutil/Msg.dart";

/*
《代码文档》
Empty 是一个空类，用于表示一个空对象。
*/
class Empty extends Msg {
  Empty();

  @override
  factory Empty.fromJson(Map<String, dynamic> json) {
    return Empty();
  }
}
