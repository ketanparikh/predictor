import 'dart:io';

import 'package:cricket_predictor/models/bracket.dart';
import 'package:cricket_predictor/models/live_score.dart';
import 'package:cricket_predictor/services/bracket_engine.dart';
import 'package:cricket_predictor/services/bracket_seed.dart';
import 'package:cricket_predictor/services/fixture_tournament_service.dart';
import 'package:cricket_predictor/services/tournament_schedule_parser.dart';
import 'package:flutter_test/flutter_test.dart';

LiveScore _completed({
  required String matchId,
  required String team1,
  required String team2,
  required String winner,
  String? dayName,
  String? matchTime,
  String? result,
}) {
  final winnerIsTeam1 = winner == team1;
  return LiveScore(
    matchId: matchId,
    team1: team1,
    team2: team2,
    status: 'completed',
    result: result ?? '$winner won',
    dayName: dayName,
    matchTime: matchTime,
    team1Runs: winnerIsTeam1 ? 80 : 60,
    team2Runs: winnerIsTeam1 ? 60 : 80,
    innings: [
      Innings(
        number: 1,
        battingTeam: team1,
        bowlingTeam: team2,
        openingStriker: 'A',
        openingNonStriker: 'B',
        openingBowler: 'C',
        runs: winnerIsTeam1 ? 80 : 60,
        completed: true,
      ),
      Innings(
        number: 2,
        battingTeam: team2,
        bowlingTeam: team1,
        openingStriker: 'D',
        openingNonStriker: 'E',
        openingBowler: 'F',
        runs: winnerIsTeam1 ? 60 : 80,
        completed: true,
      ),
    ],
  );
}

BracketScore _score({
  required String categoryId,
  required List<BracketMatch> matches,
  required Map<String, String> picks,
  required Map<String, LiveScore> scores,
}) {
  return BracketEngine.scorePicks(
    layout: BracketLayout.forId(categoryId),
    picks: BracketPicks(
      userId: 'u1',
      userName: 'Player',
      matchWinners: picks,
    ),
    officialRankMap: const {},
    officialWinnerMap: const {},
    matches: matches,
    scores: scores,
  );
}

void main() {
  late BracketScheduleData schedule;

  setUpAll(() {
    schedule = bracketScheduleFromParsed(
      TournamentScheduleParser.parse(
        File('assets/tournament_schedule_with_full_team_names.xlsx')
            .readAsBytesSync(),
      ),
    );
  });

  test('live tab fixtures use the same JCPL 4 match ids as the bracket', () {
    final parsed = TournamentScheduleParser.parse(
      File('assets/tournament_schedule_with_full_team_names.xlsx')
          .readAsBytesSync(),
    );
    final tournaments = FixtureTournamentService.tournamentsFromSchedule(parsed);
    final liveIds = {
      for (final day in tournaments)
        for (final match in day.matches) match.id,
    };
    final bracketIds = {
      for (final matches in schedule.matches.values)
        for (final match in matches) match.id,
    };

    expect(liveIds, bracketIds);
    expect(
      tournaments.expand((day) => day.matches).any(
            (match) =>
                match.category == 'girls' &&
                match.name == 'Wicket Warriors vs Star Forge',
          ),
      isTrue,
    );
  });

  test('correct pick scores +10 and wrong pick scores -5', () {
    final match = schedule.matches['mens']!.firstWhere(
      (item) => item.team1 == 'The Incredibles' && item.team2 == 'AP 47',
    );
    final scores = {
      match.id: _completed(
        matchId: match.id,
        team1: match.team1,
        team2: match.team2,
        winner: 'AP 47',
        dayName: match.date,
        matchTime: match.time,
      ),
    };

    final correct = _score(
      categoryId: 'mens',
      matches: [match],
      picks: {match.id: 'AP 47'},
      scores: scores,
    );
    final wrong = _score(
      categoryId: 'mens',
      matches: [match],
      picks: {match.id: 'The Incredibles'},
      scores: scores,
    );

    expect(correct.points, 10);
    expect(correct.correct, 1);
    expect(wrong.points, -5);
    expect(wrong.wrong, 1);
  });

  test('unfinished live matches do not change the leaderboard score', () {
    final match = schedule.matches['mens']!.first;
    final score = _score(
      categoryId: 'mens',
      matches: [match],
      picks: {match.id: match.team1},
      scores: {
        match.id: LiveScore(
          matchId: match.id,
          team1: match.team1,
          team2: match.team2,
          status: 'live',
        ),
      },
    );

    expect(score.points, 0);
    expect(score.pending, 1);
  });

  test('completed live score still counts when the live id differs', () {
    final match = schedule.matches['womens']!.first;
    final score = _score(
      categoryId: 'womens',
      matches: [match],
      picks: {match.id: match.team2},
      scores: {
        'ch-99': _completed(
          matchId: 'ch-99',
          team1: match.team1,
          team2: match.team2,
          winner: match.team2,
          dayName: match.date,
          matchTime: match.time,
        ),
      },
    );

    expect(score.points, 10);
  });

  test('repeated girls fixtures score from the matching completed live match', () {
    final girls = schedule.matches['girls']!;
    expect(girls, hasLength(3));
    final scores = {
      'live-girls-2': _completed(
        matchId: 'live-girls-2',
        team1: 'Star Forge',
        team2: 'Wicket Warriors',
        winner: 'Star Forge',
        dayName: girls[1].date,
        matchTime: girls[1].time,
      ),
    };

    expect(
      BracketEngine.officialMatchWinner(
        girls[0],
        scores,
        matches: girls,
      ),
      isNull,
    );
    expect(
      BracketEngine.officialMatchWinner(
        girls[1],
        scores,
        matches: girls,
      ),
      'Star Forge',
    );
    expect(
      BracketEngine.officialMatchWinner(
        girls[2],
        scores,
        matches: girls,
      ),
      isNull,
    );
  });

  test('leaderboard total adds mens, womens, boys and girls', () {
    final mens = schedule.matches['mens']!.first;
    final womens = schedule.matches['womens']!.first;
    final boys = schedule.matches['boys']!.first;
    final girls = schedule.matches['girls']!.first;
    final scores = {
      mens.id: _completed(
        matchId: mens.id,
        team1: mens.team1,
        team2: mens.team2,
        winner: mens.team1,
      ),
      womens.id: _completed(
        matchId: womens.id,
        team1: womens.team1,
        team2: womens.team2,
        winner: womens.team2,
      ),
      boys.id: _completed(
        matchId: boys.id,
        team1: boys.team1,
        team2: boys.team2,
        winner: boys.team1,
      ),
      girls.id: _completed(
        matchId: girls.id,
        team1: girls.team1,
        team2: girls.team2,
        winner: girls.team2,
      ),
    };

    final total = _score(
          categoryId: 'mens',
          matches: [mens],
          picks: {mens.id: mens.team1},
          scores: scores,
        ) +
        _score(
          categoryId: 'womens',
          matches: [womens],
          picks: {womens.id: womens.team1},
          scores: scores,
        ) +
        _score(
          categoryId: 'boys',
          matches: [boys],
          picks: {boys.id: boys.team1},
          scores: scores,
        ) +
        _score(
          categoryId: 'girls',
          matches: [girls],
          picks: {girls.id: girls.team2},
          scores: scores,
        );

    expect(total.points, 25);
    expect(total.correct, 3);
    expect(total.wrong, 1);
  });

  test('multiple users share the same official result and keep their own points', () {
    final match = schedule.matches['mens']!.firstWhere(
      (item) => item.team1 == 'The Incredibles' && item.team2 == 'AP 47',
    );
    final scores = {
      match.id: _completed(
        matchId: match.id,
        team1: match.team1,
        team2: match.team2,
        winner: 'AP 47',
        dayName: match.date,
        matchTime: match.time,
      ),
    };
    final official = BracketEngine.officialMatchWinner(
      match,
      scores,
      matches: [match],
    );
    expect(official, 'AP 47');

    BracketScore scoreFor(String userId, String pick) {
      return BracketEngine.scorePicks(
        layout: BracketLayout.forId('mens'),
        picks: BracketPicks(
          userId: userId,
          userName: userId,
          matchWinners: {match.id: pick},
        ),
        officialRankMap: const {},
        officialWinnerMap: const {},
        matches: [match],
        scores: scores,
      );
    }

    final users = {
      'u-correct': scoreFor('u-correct', 'AP 47'),
      'u-wrong': scoreFor('u-wrong', 'The Incredibles'),
      'u-also-correct': scoreFor('u-also-correct', 'AP 47'),
    };

    expect(users['u-correct']!.points, 10);
    expect(users['u-also-correct']!.points, 10);
    expect(users['u-wrong']!.points, -5);

    final overwritten = BracketEngine.scorePicks(
      layout: BracketLayout.forId('mens'),
      picks: BracketPicks(
        userId: 'u-wrong',
        userName: 'u-wrong',
        matchWinners: {match.id: official!},
      ),
      officialRankMap: const {},
      officialWinnerMap: const {},
      matches: [match],
      scores: scores,
    );
    expect(overwritten.points, 10);
    expect(users['u-wrong']!.points, isNot(overwritten.points));
  });

  test('saved picks restore the same score after login on another device', () {
    final match = schedule.matches['mens']!.firstWhere(
      (item) => item.team1 == 'The Incredibles' && item.team2 == 'AP 47',
    );
    final scores = {
      match.id: _completed(
        matchId: match.id,
        team1: match.team1,
        team2: match.team2,
        winner: 'AP 47',
        dayName: match.date,
        matchTime: match.time,
      ),
    };
    final original = BracketPicks(
      userId: 'user-1',
      userName: 'Player',
      matchWinners: {match.id: 'The Incredibles'},
      winners: const {'sf1': 'AP 47'},
    );
    final deviceA = BracketEngine.scorePicks(
      layout: BracketLayout.forId('mens'),
      picks: original,
      officialRankMap: const {},
      officialWinnerMap: const {},
      matches: [match],
      scores: scores,
    );

    final stored = original.toMap();
    final deviceB = BracketPicks.fromMap({
      ...stored,
      'userId': 'user-1',
    });
    final restored = BracketEngine.scorePicks(
      layout: BracketLayout.forId('mens'),
      picks: deviceB,
      officialRankMap: const {},
      officialWinnerMap: const {},
      matches: [match],
      scores: scores,
    );

    expect(deviceB.matchWinners[match.id], 'The Incredibles');
    expect(deviceB.winners['sf1'], 'AP 47');
    expect(restored.points, deviceA.points);
    expect(restored.correct, deviceA.correct);
    expect(restored.wrong, deviceA.wrong);
    expect(restored.points, -5);
  });

  test('completed result text can decide the winner without both innings', () {
    const score = LiveScore(
      matchId: 'match_mens_1',
      team1: 'The Incredibles',
      team2: 'AP 47',
      status: 'completed',
      result: 'AP 47 won by 12 runs',
    );

    expect(score.winnerName, 'AP 47');
  });
}
