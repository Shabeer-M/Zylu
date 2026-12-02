import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';

/// Debounce, then restart: only the latest search after a pause runs (FF-06, 350 ms).
EventTransformer<E> debounceRestartable<E>(Duration duration) =>
    (events, mapper) => restartable<E>()(events.debounce(duration), mapper);

extension _Debounce<T> on Stream<T> {
  Stream<T> debounce(Duration duration) {
    late StreamController<T> controller;
    Timer? timer;
    StreamSubscription<T>? subscription;
    controller = StreamController<T>(
      onListen: () {
        subscription = listen(
          (event) {
            timer?.cancel();
            timer = Timer(duration, () => controller.add(event));
          },
          onError: controller.addError,
          onDone: () {
            timer?.cancel();
            controller.close();
          },
        );
      },
      onCancel: () {
        timer?.cancel();
        return subscription?.cancel();
      },
    );
    return controller.stream;
  }
}
