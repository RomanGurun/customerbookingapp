import 'dart:async';

/// Lets any interceptor signal a 401 without holding a reference to the Cubit.
class UnauthorizedBus {
  final StreamController<void> _controller = StreamController<void>.broadcast();

  Stream<void> get stream => _controller.stream;

  void fire() => _controller.add(null);

  void dispose() => _controller.close();
}
