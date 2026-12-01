import 'dart:async';

class EventBus {
  final StreamController<Object> _controller = StreamController<Object>.broadcast();

  void emit(Object event) {
    _controller.add(event);
  }

  Stream<T> on<T>() {
    return _controller.stream.where((Object event) => event is T).cast<T>();
  }

  Future<void> dispose() async {
    await _controller.close();
  }
}

final EventBus appEventBus = EventBus();
