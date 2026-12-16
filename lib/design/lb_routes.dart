import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:page_navigation_transition/page_navigation_transition.dart';

/// A brief fade between LinkBank surfaces. Keep the native iOS back gesture.
Route<T> linkBankRoute<T>(BuildContext context, Widget page) {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  if (!reduceMotion && defaultTargetPlatform == TargetPlatform.iOS) {
    return MaterialPageRoute<T>(builder: (_) => page);
  }
  return FadePageTransition<T>(
    page: page,
    duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 210),
    reverseDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 170),
    curve: Curves.easeOut,
    reverseCurve: Curves.easeOut,
  );
}

AnimationStyle linkBankSheetMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
    ? AnimationStyle.noAnimation
    : const AnimationStyle(
        duration: Duration(milliseconds: 240),
        reverseDuration: Duration(milliseconds: 180),
      );
