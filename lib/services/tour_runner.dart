import 'package:flutter/material.dart';
import 'package:showcaseview/showcaseview.dart';

import 'first_run.dart';

/// Runs a screen's showcase tours, each one only once.
///
/// Create with the screen's state, [dispose] with it. When a tour ends
/// (finished or skipped) it is marked as seen and focus goes back to where it
/// was, so a TV remote never loses its place.
///
/// Each runner registers its own [scope] (`name#n`): two copies of a screen
/// can be alive at once (one opening while the other closes), and the one
/// closing must not unregister the one opening.
class TourRunner {
  TourRunner(String name) : scope = '$name#${_count++}' {
    final reduceMotion = WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;
    view = ShowcaseView.register(
      scope: scope,
      onFinish: _end,
      onDismiss: (_) => _end(),
      skipIfTargetNotPresent: true,
      enableAutoScroll: true,
      disableMovingAnimation: true,
      disableScaleAnimation: reduceMotion,
      semanticEnable: true,
    );
  }

  static int _count = 0;

  /// The showcase scope to give this screen's tour steps.
  final String scope;
  late final ShowcaseView view;

  String? _running;
  bool _disposed = false;
  FocusNode? _focusBefore;

  bool get isRunning => _running != null;

  /// Starts [tour] over [steps] unless it has been seen or another tour is on.
  void start(String tour, List<GlobalKey> steps) {
    if (_disposed || _running != null || FirstRun.tourSeen(tour)) return;
    _running = tour;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed || _running != tour) return;
      // Taken once the screen is built, so a TV tile that autofocuses is
      // the one focus returns to.
      _focusBefore = FocusManager.instance.primaryFocus;
      view.startShowCase(steps, delay: const Duration(milliseconds: 350));
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// Ends the running tour as if the user skipped it.
  void dismiss() {
    if (_disposed || _running == null) return;
    if (view.isShowcaseRunning) {
      view.dismiss();
    } else {
      _end();
    }
  }

  void _end() {
    final tour = _running;
    _running = null;
    if (tour != null) FirstRun.markTourSeen(tour);
    final before = _focusBefore;
    _focusBefore = null;
    if (before != null && before.context != null && before.canRequestFocus) {
      before.requestFocus();
    }
  }

  /// Takes the tour off the screen and unregisters it. A tour cut short by
  /// the screen closing is not marked as seen, so it shows next time.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _running = null;
    _focusBefore = null;
    view.unregister();
  }
}
