import 'dart:math';

import '../models/live_score.dart';
import '../models/question.dart';
import '../models/tournament.dart';
import 'live_match_linker.dart';

class PredictorEngine {
  static const questionsPerMatch = 5;
  static const correctPoints = 10;

  static const categoryOrder = ['mens', 'womens', 'boys', 'girls'];
  static const categoryNames = {
    'mens': "Men's",
    'womens': "Women's",
    'boys': 'Boys',
    'girls': 'Girls',
  };

  /// Stable across devices so every player sees the same 5 questions.
  static int stableSeed(String matchId) {
    var hash = 0;
    for (final code in matchId.codeUnits) {
      hash = 0x1fffffff & (hash * 31 + code);
    }
    return hash;
  }

  static List<Question> pickForMatch(List<Question> bank, String matchId) {
    final copy = [...bank]..shuffle(Random(stableSeed(matchId)));
    return copy.take(questionsPerMatch).toList();
  }

  static List<Tournament> categoriesFromDays(List<Tournament> days) {
    final byCategory = <String, List<MatchInfo>>{
      for (final id in categoryOrder) id: <MatchInfo>[],
    };
    for (final day in days) {
      for (final match in day.matches) {
        final category = match.category;
        if (category == null || !byCategory.containsKey(category)) continue;
        byCategory[category]!.add(match);
      }
    }
    return [
      for (final id in categoryOrder)
        if (byCategory[id]!.isNotEmpty)
          Tournament(
            id: id,
            name: categoryNames[id]!,
            matches: byCategory[id]!,
          ),
    ];
  }

  static Map<String, LiveScore> linkedScores({
    required List<MatchInfo> matches,
    required Map<String, LiveScore> scores,
  }) {
    return linkLiveScores(
      [
        for (final match in matches)
          LiveFixtureRef(
            id: match.id,
            team1: _team(match.name, 0),
            team2: _team(match.name, 1),
            date: match.date,
            time: match.time,
          ),
      ],
      scores,
    );
  }

  static bool firstBallBowled(LiveScore? score) {
    if (score == null) return false;
    if (score.isLive || score.isComplete) return true;
    if (score.team1Runs > 0 ||
        score.team2Runs > 0 ||
        score.team1Wickets > 0 ||
        score.team2Wickets > 0 ||
        score.team1Overs > 0 ||
        score.team2Overs > 0) {
      return true;
    }
    for (final innings in score.innings) {
      if (innings.legalBalls > 0 ||
          innings.events.isNotEmpty ||
          innings.thisOver.isNotEmpty ||
          innings.runs > 0 ||
          innings.wickets > 0) {
        return true;
      }
    }
    return false;
  }

  static int scoreAnswers({
    required Map<String, String> answers,
    required Map<String, String> correctAnswers,
  }) {
    var score = 0;
    for (final entry in answers.entries) {
      final correct = correctAnswers[entry.key];
      if (correct != null && entry.value == correct) {
        score += correctPoints;
      }
    }
    return score;
  }

  static String _team(String matchName, int index) {
    final parts = matchName.split(
      RegExp(r'\s+vs\s+|\s+VS\s+|\s+v\s+|\s+V\s+', caseSensitive: false),
    );
    if (index < parts.length) return parts[index].trim();
    return '';
  }
}
