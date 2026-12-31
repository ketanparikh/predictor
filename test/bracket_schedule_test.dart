import 'dart:io';

import 'package:cricket_predictor/models/bracket.dart';
import 'package:cricket_predictor/models/live_score.dart';
import 'package:cricket_predictor/services/bracket_engine.dart';
import 'package:cricket_predictor/services/bracket_seed.dart';
import 'package:cricket_predictor/services/points_table_calculator.dart';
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

  test('womens and boys have a final only, girls have no knockout', () {
    expect(
      BracketLayout.forId('mens').slots.map((slot) => slot.id),
      ['sf1', 'sf2', 'final'],
    );
    expect(
      BracketLayout.forId('womens').slots.map((slot) => slot.id),
      ['final'],
    );
    expect(
      BracketLayout.forId('boys').slots.map((slot) => slot.id),
      ['final'],
    );
    expect(BracketLayout.forId('girls').slots, isEmpty);
    expect(BracketLayout.forId('womens').hasSemis, isFalse);
    expect(BracketLayout.forId('boys').hasSemis, isFalse);
    expect(BracketLayout.forId('girls').hasKnockout, isFalse);
  });

  test('knockout teams come from the schedule points table', () {
    final schedule = TournamentScheduleParser.parse(
      File('assets/tournament_schedule_with_full_team_names.xlsx')
          .readAsBytesSync(),
    );
    final bracket = bracketScheduleFromParsed(schedule);

    final mensTable = [
      for (final team in bracket.seed['mens']!)
        {
          ...team,
          'points': team['name'] == 'AP 47' || team['name'] == 'HOY Blitzers'
              ? 4
              : team['name'] == 'The Incredibles' ||
                      team['name'] == 'TripHobo Tigers'
                  ? 2
                  : 0,
          'nrr': 0.0,
        },
    ];
    PointsTableCalculator.sortTeams('mens', mensTable);
    final mensRanks = BracketEngine.officialRanks(
      BracketLayout.forId('mens'),
      mensTable,
    );
    expect(mensRanks['A']!.first, 'AP 47');
    expect(mensRanks['B']!.first, 'HOY Blitzers');
    expect(
      BracketEngine.sidesFor(
        BracketLayout.forId('mens').slots[0],
        mensRanks,
        const {},
      ),
      ['AP 47', mensRanks['B']![1]],
    );
    expect(
      BracketEngine.sidesFor(
        BracketLayout.forId('mens').slots[1],
        mensRanks,
        const {},
      ),
      ['HOY Blitzers', mensRanks['A']![1]],
    );

    final womensTable = [
      for (final team in bracket.seed['womens']!)
        {
          ...team,
          'points': team['name'] == 'Wynisco Strikers'
              ? 6
              : team['name'] == 'HOY Supernovas'
                  ? 4
                  : 0,
          'nrr': 0.0,
        },
    ];
    PointsTableCalculator.sortTeams('womens', womensTable);
    final womensRanks = BracketEngine.officialRanks(
      BracketLayout.forId('womens'),
      womensTable,
    );
    expect(
      BracketEngine.sidesFor(
        BracketLayout.forId('womens').slots.single,
        womensRanks,
        const {},
      ),
      ['Wynisco Strikers', 'HOY Supernovas'],
    );
  });

  test('a league result does not decide the womens final', () {
    final womens = BracketLayout.forId('womens');
    const ranks = {
      'all': ['Wynisco Strikers', 'HOY Supernovas', 'Global Titans'],
    };
    const match = BracketMatch(
      id: 'match_womens_9',
      team1: 'Wynisco Strikers',
      team2: 'HOY Supernovas',
      group: 'all',
    );
    final winners = BracketEngine.officialWinners(
      layout: womens,
      ranks: ranks,
      scores: [
        LiveScore(
          matchId: match.id,
          team1: match.team1,
          team2: match.team2,
          status: 'completed',
          result: 'Wynisco Strikers won',
        ),
      ],
      adminWinners: const {},
      matches: [match],
    );
    expect(winners['final'], isNull);
  });
}
