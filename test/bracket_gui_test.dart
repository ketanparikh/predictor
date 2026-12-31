import 'package:cricket_predictor/screens/home/bracket/bracket_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('bracket hub shows categories, scoring, and leaderboard',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: BracketTab()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('JCPL 4 BRACKET'), findsOneWidget);
    expect(find.text('Correct +10'), findsOneWidget);
    expect(find.text('Wrong −5'), findsOneWidget);
    expect(find.text("Men's"), findsOneWidget);
    expect(find.text("Women's"), findsOneWidget);
    expect(find.text('Boys'), findsOneWidget);
    expect(find.text('Girls'), findsOneWidget);
    expect(find.text('Leaderboard'), findsOneWidget);
    expect(find.textContaining('teams'), findsWidgets);
    expect(find.textContaining('matches'), findsWidgets);
  });
}
