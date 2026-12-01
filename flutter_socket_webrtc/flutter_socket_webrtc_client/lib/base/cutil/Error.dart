import "dart:core";

/*
《代码文档》
LocalizedError 是一个抽象类，用于表示一个本地化错误。
LocalizedError 的子类需要实现 localizedDescription 方法，用于返回错误描述。
*/
abstract class LocalizedError implements Exception {
  String get localizedDescription;
}

/*
《代码文档》
RuntimeError 是一个抽象类，用于表示一个运行时错误。
RuntimeError 的子类需要实现 cause 方法，用于返回错误原因。
*/
abstract class RuntimeError implements Exception {
  Error get cause;
}

/*
《代码文档》
MetaError 是一个抽象类，用于表示一个元错误（带原数据的）。
*/
class MetaError extends LocalizedError {
  MetaError(this.name, this.message, {this.data});

  String name;
  String message;
  dynamic data;

  @override
  String get localizedDescription => message;
}
