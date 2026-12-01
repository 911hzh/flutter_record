/*
《代码文档》
Subscription 是一个类，用于管理一个订阅。
*/
class Subscription {
  Function handler;
  Subscription(this.handler);

  Future<void> cancel() async {
    await handler();
  }
}
