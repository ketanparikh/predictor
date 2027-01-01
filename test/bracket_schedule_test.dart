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

  test('knockout stays empty until league matches count on the points table', () {
    final schedule = TournamentScheduleParser.parse(
      File('assets/tournament_schedule_with_full_team_names.xlsx')
          .readAsBytesSync(),
    );
    final bracket = bracketScheduleFromParsed(schedule);
    final mens = BracketLayout.forId('mens');
    final matches = bracket.matches['mens']!;
    final empty = BracketEngine.knockoutRanks(
      layout: mens,
      standings: bracket.seed['mens']!,
      matches: matches,
      scores: const {},
    );
    expect(empty['A'], isEmpty);
    expect(empty['B'], isEmpty);
    expect(
      BracketEngine.sidesFor(mens.slots.first, empty, const {}),
      ['', ''],
    );

    LiveScore completed(BracketMatch match) {
      return LiveScore(
        matchId: match.id,
        team1: match.team1,
        team2: match.team2,
        status: 'completed',
        result: '${match.team1} won',
        dayName: match.date,
        matchTime: match.time,
        team1Runs: 80,
        team2Runs: 60,
        innings: [
          Innings(
            number: 1,
            battingTeam: match.team1,
            bowlingTeam: match.team2,
            openingStriker: 'A',
            openingNonStriker: 'B',
            openingBowler: 'C',
            runs: 80,
            completed: true,
          ),
          Innings(
            number: 2,
            battingTeam: match.team2,
            bowlingTeam: match.team1,
            openingStriker: 'D',
            openingNonStriker: 'E',
            openingBowler: 'F',
            runs: 60,
            completed: true,
          ),
        ],
      );
    }

    final partial = {
      matches.first.id: completed(matches.first),
    };
    expect(
      BracketEngine.knockoutRanks(
        layout: mens,
        standings: bracket.seed['mens']!,
        matches: matches,
        scores: partial,
      )['A'],
      isEmpty,
    );

    final allScores = {
      for (final match in matches) match.id: completed(match),
    };
    final live = PointsTableCalculator.merge(
      seedByCategory: bracket.seed,
      scores: allScores.values,
    );
    final filled = BracketEngine.knockoutRanks(
      layout: mens,
      standings: live['mens']!,
      matches: matches,
      scores: allScores,
    );
    expect(filled['A'], isNotEmpty);
    expect(filled['B'], isNotEmpty);
    expect(
      BracketEngine.sidesFor(mens.slots.first, filled, const {}),
      [filled['A']!.first, filled['B']![1]],
    );
  });

  test('predicted knockout ranks follow the player league picks', () {
    final schedule = TournamentScheduleParser.parse(
      File('assets/tournament_schedule_with_full_team_names.xlsx')
          .readAsBytesSync(),
    );
    final bracket = bracketScheduleFromParsed(schedule);
    final mens = BracketLayout.forId('mens');
    final matches = bracket.matches['mens']!;
    final league = matches
        .where((match) =>
            BracketEngine.canonicalName(bracket.seed['mens']!, match.team1) !=
                null &&
            BracketEngine.canonicalName(bracket.seed['mens']!, match.team2) !=
                null)
        .toList();
    expect(
      BracketEngine.predictedKnockoutRanks(
        layout: mens,
        seed: bracket.seed['mens']!,
        matches: matches,
        matchWinners: const {},
        scores: const {},
      )['A'],
      isEmpty,
    );

    final picks = {
      for (final match in league) match.id: match.team1,
    };
    final predicted = BracketEngine.predictedKnockoutRanks(
      layout: mens,
      seed: bracket.seed['mens']!,
      matches: matches,
      matchWinners: picks,
      scores: const {},
    );
    expect(predicted['A'], isNotEmpty);
    expect(predicted['B'], isNotEmpty);
    expect(
      BracketEngine.sidesFor(mens.slots.first, predicted, const {}),
      [predicted['A']!.first, predicted['B']![1]],
    );
  });

  test('womens final still scores when the same teams met in the league', () {
    final schedule = TournamentScheduleParser.parse(
      File('assets/tournament_schedule_with_full_team_names.xlsx')
          .readAsBytesSync(),
    );
    final bracket = bracketScheduleFromParsed(schedule);
    final layout = BracketLayout.forId('womens');
    final matches = bracket.matches['womens']!;
    final league = matches.first;
    final scores = {
      league.id: LiveScore(
        matchId: league.id,
        team1: league.team1,
        team2: league.team2,
        status: 'completed',
        result: '${league.team1} won',
        innings: [
          Innings(
            number: 1,
            battingTeam: league.team1,
            bowlingTeam: league.team2,
            openingStriker: 'A',
            openingNonStriker: 'B',
            openingBowler: 'C',
            runs: 80,
            completed: true,
          ),
          Innings(
            number: 2,
            battingTeam: league.team2,
            bowlingTeam: league.team1,
            openingStriker: 'D',
            openingNonStriker: 'E',
            openingBowler: 'F',
            runs: 60,
            completed: true,
          ),
        ],
      ),
      'womens-final': LiveScore(
        matchId: 'womens-final',
        team1: league.team1,
        team2: league.team2,
        status: 'completed',
        result: '${league.team2} won',
        innings: [
          Innings(
            number: 1,
            battingTeam: league.team1,
            bowlingTeam: league.team2,
            openingStriker: 'A',
            openingNonStriker: 'B',
            openingBowler: 'C',
            runs: 50,
            completed: true,
          ),
          Innings(
            number: 2,
            battingTeam: league.team2,
            bowlingTeam: league.team1,
            openingStriker: 'D',
            openingNonStriker: 'E',
            openingBowler: 'F',
            runs: 51,
            completed: true,
          ),
        ],
      ),
    };
    final ranks = {
      'all': [league.team1, league.team2],
    };
    final official = BracketEngine.officialWinners(
      layout: layout,
      ranks: ranks,
      scores: scores.values,
      adminWinners: const {},
      matches: matches,
    );
    expect(official['final'], league.team2);

    final scored = BracketEngine.scorePicks(
      layout: layout,
      picks: BracketPicks(
        userId: 'u1',
        userName: 'Player',
        winners: {'final': league.team2},
      ),
      officialRankMap: ranks,
      officialWinnerMap: official,
      matches: matches,
      scores: scores,
    );
    expect(scored.correct, 1);
    expect(scored.points, 10);
  });
}
