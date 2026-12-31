import 'dart:io';

import 'package:cricket_predictor/services/bracket_seed.dart';
import 'package:cricket_predictor/services/tournament_schedule_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('bracket challenge uses the JCPL 4 workbook fixtures', () {
    final schedule = TournamentScheduleParser.parse(
      File('assets/tournament_schedule_with_full_team_names.xlsx')
          .readAsBytesSync(),
    );
    final bracket = bracketScheduleFromParsed(schedule);

    expect(
      bracket.seed['mens']!.map((team) => team['name']),
      containsAll(['AP 47', 'HOY Blitzers', 'TripHobo Tigers']),
    );
    expect(
      bracket.seed['girls']!.map((team) => team['name']),
      ['Wicket Warriors', 'Star Forge'],
    );

    final mens = bracket.matches['mens']!;
    expect(mens, isNotEmpty);
    expect(
      mens.any(
        (match) =>
            match.team1 == 'The Incredibles' && match.team2 == 'AP 47',
      ),
      isTrue,
    );
    expect(
      mens.every((match) => match.team2.isNotEmpty),
      isTrue,
    );
    expect(mens.first.date, 'Jan 09, 2027');

    final girls = bracket.matches['girls']!;
    expect(girls, hasLength(3));
    expect(
      girls.every(
        (match) =>
            match.team1 == 'Wicket Warriors' && match.team2 == 'Star Forge',
      ),
      isTrue,
    );
    expect(bracket.matches['womens'], isNotEmpty);
    expect(bracket.matches['boys'], isNotEmpty);
  });
}
