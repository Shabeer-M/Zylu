import 'package:flutter/material.dart';

import 'app_loading_state.dart';

/// Full-area loading indicator (the app-wide convenience for [AppLoadingState]).
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message = 'Loading…'});

  final String message;

  @override
  Widget build(BuildContext context) => AppLoadingState(message: message);
}
