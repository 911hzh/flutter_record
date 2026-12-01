import "Codable.dart";

/*
《代码文档》
Msg 是一个抽象类，用于表示一个消息。
Msg 的子类需要实现 naming 方法，用于返回消息的名称（这会便于自动从json转成对应的子类）
*/
abstract class Msg extends Codable {
  String get naming {
    return "";
  }
}
