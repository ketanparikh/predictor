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

  /// Questions in the same group ask about the same match event.
  static const relatedGroups = {
    'pb_q1': 'fours',
    'pb_q7': 'fours',
    'pb_q6': 'sixes',
    'pb_q27': 'sixes',
    'pb_q4': 'wickets',
    'pb_q8': 'wickets',
    'pb_q10': 'wickets',
    'pb_q28': 'wickets',
    'pb_q5': 'top_score',
    'pb_q9': 'top_score',
    'pb_q24': 'top_score',
    'pb_q11': 'first_four',
    'pb_q12': 'first_four',
    'pb_q13': 'last_four',
    'pb_q14': 'last_four',
    'pb_q17': 'runouts',
    'pb_q22': 'runouts',
    'pb_q3': 'runs',
    'pb_q18': 'runs',
  };

  static String relatedGroup(Question question) =>
      relatedGroups[question.id] ?? question.id;

  static List<Question> pickForMatch(List<Question> bank, String matchId) {
    final copy = [...bank]..shuffle(Random(stableSeed(matchId)));
    final picked = <Question>[];
    final usedIds = <String>{};
    final usedGroups = <String>{};

    for (final question in copy) {
      if (picked.length >= questionsPerMatch) break;
      if (!usedIds.add(question.id)) continue;
      if (!usedGroups.add(relatedGroup(question))) continue;
      picked.add(question);
    }

    if (picked.length < questionsPerMatch) {
      for (final question in copy) {
        if (picked.length >= questionsPerMatch) break;
        if (picked.any((item) => item.id == question.id)) continue;
        picked.add(question);
      }
    }
    return picked;
  }

  /// Parses JCPL slot labels such as `7–8 AM` and `11 AM–12 PM`.
  static DateTime? matchStart(String date, String? time) {
    DateTime matchDate;
    try {
      matchDate = DateTime.parse(date);
    } catch (_) {
      return null;
    }
    final start = startHourMinute(time);
    return DateTime(
      matchDate.year,
      matchDate.month,
      matchDate.day,
      start.$1,
      start.$2,
    );
  }

  static (int, int) startHourMinute(String? time) {
    if (time == null || time.trim().isEmpty || time.trim() == 'TBD') {
      return (9, 0);
    }
    final raw = time.trim();

    final splitMeridiem = RegExp(
      r'^(\d{1,2})(?::(\d{2}))?\s*(AM|PM)\s*[–-]\s*(\d{1,2})(?::(\d{2}))?\s*(AM|PM)$',
      caseSensitive: false,
    ).firstMatch(raw);
    if (splitMeridiem != null) {
      return (
        _toHour(
          int.parse(splitMeridiem.group(1)!),
          splitMeridiem.group(3)!,
        ),
        int.tryParse(splitMeridiem.group(2) ?? '') ?? 0,
      );
    }

    final sharedMeridiem = RegExp(
      r'^(\d{1,2})(?::(\d{2}))?\s*[–-]\s*(\d{1,2})(?::(\d{2}))?\s*(AM|PM)$',
      caseSensitive: false,
    ).firstMatch(raw);
    if (sharedMeridiem != null) {
      return (
        _toHour(
          int.parse(sharedMeridiem.group(1)!),
          sharedMeridiem.group(5)!,
        ),
        int.tryParse(sharedMeridiem.group(2) ?? '') ?? 0,
      );
    }

    final clock = RegExp(
      r'^(\d{1,2})(?::(\d{2}))?\s*(AM|PM)$',
      caseSensitive: false,
    ).firstMatch(raw);
    if (clock != null) {
      return (
        _toHour(int.parse(clock.group(1)!), clock.group(3)!),
        int.tryParse(clock.group(2) ?? '') ?? 0,
      );
    }

    final twentyFour = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(raw);
    if (twentyFour != null) {
      return (
        int.parse(twentyFour.group(1)!),
        int.parse(twentyFour.group(2)!),
      );
    }

    return (9, 0);
  }

  static int _toHour(int hour, String meridiem) {
    final ap = meridiem.toUpperCase();
    if (ap == 'PM' && hour != 12) return hour + 12;
    if (ap == 'AM' && hour == 12) return 0;
    return hour;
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
