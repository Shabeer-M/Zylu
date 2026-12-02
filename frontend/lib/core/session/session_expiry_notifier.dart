import 'dart:async';

/// Lets the network layer report "the session is no longer valid" (a 401 on a protected call)
/// to AuthBloc without importing presentation code (ARCHITECTURE §4.2).
class SessionExpiryNotifier {
  final _controller = StreamController<void>.broadcast();

  Stream<void> get expirations => _controller.stream;

  void notifyExpired() => _controller.add(null);

  Future<void> dispose() => _controller.close();
}
