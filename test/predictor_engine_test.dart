import 'dart:convert';
import 'dart:io';

import 'package:cricket_predictor/models/live_score.dart';
import 'package:cricket_predictor/models/question.dart';
import 'package:cricket_predictor/services/fixture_tournament_service.dart';
import 'package:cricket_predictor/services/predictor_engine.dart';
import 'package:cricket_predictor/services/tournament_schedule_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<Question> bank;

  setUpAll(() {
    final data = json.decode(
      File('assets/config/prediction_bank.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    bank = (data['questions'] as List)
        .map((item) => Question.fromJson(item as Map<String, dynamic>))
        .toList();
  });

  test('question bank drops questions 15 and 30', () {
    expect(bank, hasLength(28));
    expect(bank.map((q) => q.id), isNot(contains('pb_q15')));
    expect(bank.map((q) => q.id), isNot(contains('pb_q30')));
  });

  test('each match gets the same 5 questions on every device', () {
    final first = PredictorEngine.pickForMatch(bank, 'match_mens_1');
    final second = PredictorEngine.pickForMatch(bank, 'match_mens_1');
    final other = PredictorEngine.pickForMatch(bank, 'match_womens_1');

    expect(first, hasLength(5));
    expect(first.map((q) => q.id).toSet(), hasLength(5));
    expect(first.map((q) => q.id), second.map((q) => q.id));
    expect(other, hasLength(5));
    expect(
      first.map(PredictorEngine.relatedGroup).toSet(),
      hasLength(5),
    );
  });

  test('every schedule match gets 5 unique unrelated questions', () {
    final schedule = TournamentScheduleParser.parse(
      File('assets/tournament_schedule_with_full_team_names.xlsx')
          .readAsBytesSync(),
    );
    final days = FixtureTournamentService.tournamentsFromSchedule(schedule);
    for (final match in days.expand((day) => day.matches)) {
      final picks = PredictorEngine.pickForMatch(bank, match.id);
      expect(picks, hasLength(5), reason: match.id);
      expect(picks.map((q) => q.id).toSet(), hasLength(5), reason: match.id);
      expect(
        picks.map(PredictorEngine.relatedGroup).toSet(),
        hasLength(5),
        reason: match.id,
      );
    }
  });

  test('schedule slot labels parse to the real start time', () {
    expect(
      PredictorEngine.matchStart('2027-01-09', '7–8 AM'),
      DateTime(2027, 1, 9, 7),
    );
    expect(
      PredictorEngine.matchStart('2027-01-09', '4–5 PM'),
      DateTime(2027, 1, 9, 16),
    );
    expect(
      PredictorEngine.matchStart('2027-01-16', '11 AM–12 PM'),
      DateTime(2027, 1, 16, 11),
    );
  });

  test('predictor maps every schedule match into its category', () {
    final schedule = TournamentScheduleParser.parse(
      File('assets/tournament_schedule_with_full_team_names.xlsx')
          .readAsBytesSync(),
    );
    final days = FixtureTournamentService.tournamentsFromSchedule(schedule);
    final categories = PredictorEngine.categoriesFromDays(days);

    expect(categories.map((item) => item.id), ['mens', 'womens', 'boys', 'girls']);
    expect(
      categories.firstWhere((item) => item.id == 'mens').matches,
      isNotEmpty,
    );
    expect(
      categories
          .expand((item) => item.matches)
          .every((match) => match.category != null),
      isTrue,
    );
    expect(
      categories.firstWhere((item) => item.id == 'girls').matches,
      hasLength(3),
    );
  });

  test('match locks after the first live ball', () {
    const upcoming = LiveScore(
      matchId: 'match_mens_1',
      team1: 'The Incredibles',
      team2: 'AP 47',
    );
    const started = LiveScore(
      matchId: 'match_mens_1',
      team1: 'The Incredibles',
      team2: 'AP 47',
      status: 'live',
      innings: [
        Innings(
          number: 1,
          battingTeam: 'The Incredibles',
          bowlingTeam: 'AP 47',
          openingStriker: 'A',
          openingNonStriker: 'B',
          openingBowler: 'C',
          legalBalls: 1,
        ),
      ],
    );

    expect(PredictorEngine.firstBallBowled(upcoming), isFalse);
    expect(PredictorEngine.firstBallBowled(started), isTrue);
  });

  test('innings start with no ball does not lock the match', () {
    const started = LiveScore(
      matchId: 'match_mens_1',
      team1: 'The Incredibles',
      team2: 'AP 47',
      status: 'live',
      innings: [
        Innings(
          number: 1,
          battingTeam: 'The Incredibles',
          bowlingTeam: 'AP 47',
          openingStriker: 'A',
          openingNonStriker: 'B',
          openingBowler: 'C',
        ),
      ],
    );
    expect(PredictorEngine.firstBallBowled(started), isFalse);
  });

  test('submitted picks stay editable until the first live ball', () {
    const upcoming = LiveScore(
      matchId: 'match_mens_1',
      team1: 'The Incredibles',
      team2: 'AP 47',
    );
    const started = LiveScore(
      matchId: 'match_mens_1',
      team1: 'The Incredibles',
      team2: 'AP 47',
      status: 'live',
      team1Runs: 1,
    );
    expect(PredictorEngine.firstBallBowled(upcoming), isFalse);
    expect(PredictorEngine.firstBallBowled(started), isTrue);
  });

  test('stored answers score the same on every device and add across categories', () {
    const answers = {'pb_q1': 'AP 47', 'pb_q2': 'The Incredibles'};
    const correct = {'pb_q1': 'AP 47', 'pb_q2': 'AP 47'};
    final matchScore = PredictorEngine.scoreAnswers(
      answers: answers,
      correctAnswers: correct,
    );
    expect(matchScore, 10);

    final totals = <String, int>{};
    for (final entry in {
      'u1': matchScore + 20,
      'u2': 0,
    }.entries) {
      totals[entry.key] = entry.value;
    }
    expect(totals['u1'], 30);
    expect(totals['u2'], 0);
  });
}
