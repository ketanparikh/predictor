import 'package:cricket_predictor/screens/home/schedule_declared_carousel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('announces that the schedule is declared and opens it',
      (tester) async {
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ScheduleDeclaredCarousel(onOpenSchedule: () => opened++),
        ),
      ),
    );

    expect(find.text('Schedule is declared'), findsOneWidget);
    expect(find.text('8–17 JANUARY 2027'), findsNothing);

    await tester.tap(find.text('View schedule'));
    expect(opened, 1);

    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('Opening night to the finals'), findsOneWidget);
    expect(find.text('8–17 JANUARY 2027'), findsOneWidget);
  });
}
