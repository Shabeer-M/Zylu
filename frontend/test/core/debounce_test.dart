import 'package:bloc/bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zylu_ems/core/utils/debounce.dart';

class _Bloc extends Bloc<String, List<String>> {
  _Bloc() : super(const []) {
    on<String>((event, emit) => emit([...state, event]), transformer: debounceRestartable(const Duration(milliseconds: 50)));
  }
}

void main() {
  test('only the last event after a pause is handled', () async {
    final bloc = _Bloc()
      ..add('r')
      ..add('ra')
      ..add('rao');
    await Future<void>.delayed(const Duration(milliseconds: 120));

    expect(bloc.state, ['rao']);
    await bloc.close();
  });
}
