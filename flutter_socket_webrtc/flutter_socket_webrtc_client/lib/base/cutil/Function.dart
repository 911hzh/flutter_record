import "package:flutter_socket_webrtc/base/cutil/Result.dart";

/*
《代码文档》
naming 是一个方法，用于获取对象的名称。
*/
String naming(dynamic object) {
  if (object is String) {
    return object;
  }
  if (object is Type) {
    return (object).toString().replaceAll(RegExp(r"<.*>"), "");
  }
  return object.runtimeType.toString().replaceAll(RegExp(r"<.*>"), "");
}

/*
《代码文档》
typing 是一个方法，用于获取对象的类型。
*/
Object typing(dynamic object) {
  if (object is String) {
    return object;
  }
  if (object is Type) {
    return object;
  }
  return object.runtimeType;
}

/*
《代码文档》
runFuture 是一个方法，用于运行一个异步任务，并返回一个结果。
*/
Future<Result<T>> runFuture<T>(Future<T> future) async {
  try {
    var result = await future;
    return Result.fromValue(result);
  } catch (error) {
    return Result.fromError(error);
  }
}

/*
《代码文档》
runBlocking 是一个方法，用于运行一个同步任务，并返回一个结果。
*/
Result<T> runBlocking<T>(T Function() block) {
  try {
    var result = block();
    return Result.fromValue(result);
  } catch (error) {
    return Result.fromError(error);
  }
}
