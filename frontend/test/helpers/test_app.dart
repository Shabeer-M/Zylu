import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zylu_ems/core/theme/app_theme.dart';

/// A themed app around [home]. Animations are disabled (reduced motion), so tests can settle
/// even with looping effects such as shimmer and the floating illustrations.
Widget testApp(Widget home, {bool reduceMotion = true}) => MaterialApp(
      theme: AppTheme.light(),
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion), child: child!),
      home: home,
    );

/// Sets the logical window size for a widget test.
void useWindow(WidgetTester tester, Size size, {double textScale = 1}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
}

/// Representative window sizes (phones, tablet, laptop breakpoints, monitors).
const windowSizes = <String, Size>{
  'phone-small 320x640': Size(320, 640),
  'phone 390x844': Size(390, 844),
  'tablet 800x1024': Size(800, 1024),
  'edge 1023x768': Size(1023, 768),
  'laptop 1024x768': Size(1024, 768),
  'desktop 1440x900': Size(1440, 900),
  'monitor 1920x1080': Size(1920, 1080),
};
