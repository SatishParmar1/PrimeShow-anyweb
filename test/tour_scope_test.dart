import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime/design/widgets/lb_tour.dart';
import 'package:prime/services/tour_runner.dart';

Widget _step(String scope) => MaterialApp(
  home: Scaffold(
    body: LbTourStep(
      showcaseKey: GlobalKey(),
      scope: scope,
      title: 'Step',
      body: 'Body',
      step: 1,
      total: 1,
      child: const Text('target'),
    ),
  ),
);

void main() {
  testWidgets(
    'a closing screen does not unregister the one opening in its place',
    (tester) async {
      // "Switch to": the new site page registers before the old one closes.
      final closing = TourRunner('shell');
      final opening = TourRunner('shell');
      expect(opening.scope, isNot(closing.scope));
      closing.dispose();

      await tester.pumpWidget(_step(opening.scope));
      expect(tester.takeException(), isNull);
      expect(find.text('target'), findsOneWidget);

      opening.dispose();
      opening.dispose(); // twice is harmless
    },
  );

  testWidgets('a step whose tour is gone shows its content alone', (
    tester,
  ) async {
    await tester.pumpWidget(_step('never-registered'));
    expect(tester.takeException(), isNull);
    expect(find.text('target'), findsOneWidget);
  });
}
