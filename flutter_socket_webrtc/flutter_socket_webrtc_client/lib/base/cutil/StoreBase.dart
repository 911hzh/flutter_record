import "package:flutter_bloc/flutter_bloc.dart";

/*
《代码文档》
StoreBase 是一个抽象类，Store的基类。
*/
abstract class StoreBase<State> extends BlocBase<State> {
  StoreBase(super.state);

  Future<State> get();

  dirty() {}

  renew() {}
}
