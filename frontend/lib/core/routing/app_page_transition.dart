import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_animations.dart';

/// The app's page transition: a soft fade with a slight upward slide. Skipped entirely when the
/// user asked for reduced motion.
CustomTransitionPage<T> appPage<T>({required GoRouterState state, required Widget child}) => CustomTransitionPage<T>(
      key: state.pageKey,
      name: state.name ?? state.matchedLocation,
      child: child,
      transitionDuration: AppAnimations.page,
      reverseTransitionDuration: AppAnimations.base,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (AppAnimations.reduced(context)) return child;
        final curved = CurvedAnimation(parent: animation, curve: AppAnimations.standard, reverseCurve: AppAnimations.exit);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(position: Tween<Offset>(begin: const Offset(0, 0.025), end: Offset.zero).animate(curved), child: child),
        );
      },
    );
