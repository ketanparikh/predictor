import 'package:cricket_predictor/screens/home/home_wish_carousel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('wish carousel is only the calendar day itself', () {
    expect(homeWishFor(DateTime(2026, 12, 24, 23, 59)), isNull);
    expect(homeWishFor(DateTime(2026, 12, 25, 0, 0)), HomeWish.christmas);
    expect(homeWishFor(DateTime(2026, 12, 25, 23, 59)), HomeWish.christmas);
    expect(homeWishFor(DateTime(2026, 12, 26, 0, 1)), isNull);

    expect(homeWishFor(DateTime(2026, 12, 31, 23, 59)), isNull);
    expect(homeWishFor(DateTime(2027, 1, 1, 0, 0)), HomeWish.newYear);
    expect(homeWishFor(DateTime(2027, 1, 1, 18, 30)), HomeWish.newYear);
    expect(homeWishFor(DateTime(2027, 1, 2, 0, 0)), isNull);
    expect(homeWishFor(DateTime(2026, 12, 11)), isNull);
  });

  testWidgets('christmas carousel shows the greeting', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: HomeWishCarousel(wish: HomeWish.christmas, year: 2026),
        ),
      ),
    );
    expect(find.text('Merry Christmas'), findsOneWidget);
    expect(find.text('From everyone at JCPL'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('Have a bright and joyful day'), findsOneWidget);
  });

  testWidgets('new year carousel shows the year on a celebration card', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: HomeWishCarousel(wish: HomeWish.newYear, year: 2027),
        ),
      ),
    );
    expect(find.text('Happy New Year'), findsOneWidget);
    expect(find.text('2027'), findsOneWidget);
    expect(find.text('Let the celebrations begin'), findsOneWidget);
  });
}
