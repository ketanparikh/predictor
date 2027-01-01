import 'package:intl/intl.dart';

import '../models/live_score.dart';
import '../utils/jcpl_match_ids.dart';
import '../utils/jcpl_team_names.dart';
import '../utils/match_teams.dart';

class LiveFixtureRef {
  final String id;
  final String team1;
  final String team2;
  final String? date;
  final String? time;

  const LiveFixtureRef({
    required this.id,
    required this.team1,
    required this.team2,
    this.date,
    this.time,
  });
}

/// Attach each Live tab score to at most one fixture.
///
/// Fixture ids win first. Remaining scores match by team names, preferring the
/// same date and time so repeated pairings stay on the correct match.
Map<String, LiveScore> linkLiveScores(
  List<LiveFixtureRef> fixtures,
  Map<String, LiveScore> scores,
) {
  final currentScores = {
    for (final entry in scores.entries)
      if (!isLegacyJcpl3MatchId(entry.key) &&
          !isLegacyJcpl3MatchId(entry.value.matchId))
        entry.key: entry.value,
  };
  scores = currentScores;
  final linked = <String, LiveScore>{};
  final used = <String>{};

  for (final fixture in fixtures) {
    final direct = scores[fixture.id];
    if (direct == null) continue;
    linked[fixture.id] = direct;
    used.add(direct.matchId);
  }

  for (final fixture in fixtures) {
    if (linked.containsKey(fixture.id)) continue;
    final match = _bestUnusedScore(
      fixture,
      scores.values,
      used,
      datedOnly: true,
    );
    if (match == null) continue;
    linked[fixture.id] = match;
    used.add(match.matchId);
  }

  for (final fixture in fixtures) {
    if (linked.containsKey(fixture.id)) continue;
    final match = _bestUnusedScore(
      fixture,
      scores.values,
      used,
      datedOnly: false,
    );
    if (match == null) continue;
    linked[fixture.id] = match;
    used.add(match.matchId);
  }

  return linked;
}

LiveScore? _bestUnusedScore(
  LiveFixtureRef fixture,
  Iterable<LiveScore> scores,
  Set<String> used, {
  required bool datedOnly,
}) {
  LiveScore? best;
  for (final score in scores) {
    if (used.contains(score.matchId)) continue;
    if (!_sameFixtureTeams(score, fixture)) {
      continue;
    }
    if (datedOnly) {
      if (!_sameSlot(fixture, score)) continue;
    } else if (_slotConflicts(fixture, score)) {
      continue;
    }
    best = _prefer(best, score);
  }
  return best;
}

LiveScore _prefer(LiveScore? current, LiveScore next) {
  if (current == null) return next;
  final currentRank = _statusRank(current.status);
  final nextRank = _statusRank(next.status);
  if (nextRank < currentRank) return next;
  return current;
}

int _statusRank(String status) {
  switch (status) {
    case 'completed':
      return 0;
    case 'live':
      return 1;
    default:
      return 2;
  }
}

bool _sameFixtureTeams(LiveScore score, LiveFixtureRef fixture) {
  if (matchHasTeams(score.team1, score.team2, fixture.team1, fixture.team2)) {
    return true;
  }
  return (JcplTeamNames.same(score.team1, fixture.team1) &&
          JcplTeamNames.same(score.team2, fixture.team2)) ||
      (JcplTeamNames.same(score.team1, fixture.team2) &&
          JcplTeamNames.same(score.team2, fixture.team1));
}

bool _slotConflicts(LiveFixtureRef fixture, LiveScore score) {
  final fixtureDate = _normalizeDate(fixture.date);
  final scoreDate = _scoreDate(score);
  if (fixtureDate != null && scoreDate != null && fixtureDate != scoreDate) {
    return true;
  }
  return !_timesCompatible(fixture.time, score.matchTime);
}

bool _sameSlot(LiveFixtureRef fixture, LiveScore score) {
  final fixtureDate = _normalizeDate(fixture.date);
  final scoreDate = _scoreDate(score);
  if (fixtureDate != null && scoreDate != null && fixtureDate != scoreDate) {
    return false;
  }
  if (!_timesCompatible(fixture.time, score.matchTime)) {
    return false;
  }
  final fixtureTime = _normalizeTime(fixture.time);
  final scoreTime = _normalizeTime(score.matchTime);
  return (fixtureDate != null && scoreDate != null) ||
      (fixtureTime.isNotEmpty && scoreTime.isNotEmpty);
}

String? _scoreDate(LiveScore score) {
  return _normalizeDate(score.matchDate) ?? _normalizeDate(score.dayName);
}

bool _timesCompatible(String? fixtureTime, String? scoreTime) {
  final fixture = _normalizeTime(fixtureTime);
  final score = _normalizeTime(scoreTime);
  if (fixture.isEmpty || score.isEmpty) return true;
  if (fixture == score) return true;
  final fixtureRange = _minuteRange(fixtureTime);
  final scoreClock = _clockMinutes(scoreTime);
  if (fixtureRange != null && scoreClock != null) {
    return scoreClock >= fixtureRange.$1 && scoreClock <= fixtureRange.$2;
  }
  final scoreRange = _minuteRange(scoreTime);
  final fixtureClock = _clockMinutes(fixtureTime);
  if (scoreRange != null && fixtureClock != null) {
    return fixtureClock >= scoreRange.$1 && fixtureClock <= scoreRange.$2;
  }
  return fixture.contains('-') || score.contains('-');
}

int? _clockMinutes(String? raw) {
  final value = (raw ?? '').trim();
  if (value.isEmpty) return null;
  final clock = RegExp(
    r'^(\d{1,2})(?::(\d{2}))?\s*(AM|PM)$',
    caseSensitive: false,
  ).firstMatch(value);
  if (clock == null) return null;
  var hour = int.parse(clock.group(1)!);
  final minute = int.tryParse(clock.group(2) ?? '') ?? 0;
  final meridiem = clock.group(3)!.toUpperCase();
  if (meridiem == 'PM' && hour != 12) hour += 12;
  if (meridiem == 'AM' && hour == 12) hour = 0;
  return hour * 60 + minute;
}

(int, int)? _minuteRange(String? raw) {
  final value = (raw ?? '').trim();
  if (value.isEmpty) return null;
  final split = RegExp(
    r'^(\d{1,2})(?::(\d{2}))?\s*(AM|PM)\s*[–-]\s*(\d{1,2})(?::(\d{2}))?\s*(AM|PM)$',
    caseSensitive: false,
  ).firstMatch(value);
  if (split != null) {
    final start = _clockMinutes(
      '${split.group(1)}:${split.group(2) ?? '00'} ${split.group(3)}',
    );
    final end = _clockMinutes(
      '${split.group(4)}:${split.group(5) ?? '00'} ${split.group(6)}',
    );
    if (start == null || end == null) return null;
    return (start, end);
  }
  final shared = RegExp(
    r'^(\d{1,2})(?::(\d{2}))?\s*[–-]\s*(\d{1,2})(?::(\d{2}))?\s*(AM|PM)$',
    caseSensitive: false,
  ).firstMatch(value);
  if (shared == null) return null;
  final meridiem = shared.group(5)!;
  final start = _clockMinutes(
    '${shared.group(1)}:${shared.group(2) ?? '00'} $meridiem',
  );
  final end = _clockMinutes(
    '${shared.group(3)}:${shared.group(4) ?? '00'} $meridiem',
  );
  if (start == null || end == null) return null;
  return (start, end);
}

String? _normalizeDate(String? raw) {
  final value = raw?.trim() ?? '';
  if (value.isEmpty) return null;
  final iso = DateTime.tryParse(value);
  if (iso != null) return DateFormat('yyyy-MM-dd').format(iso);
  for (final pattern in ['MMM dd, yyyy', 'MMM d, yyyy', 'dd MMM yyyy']) {
    try {
      return DateFormat('yyyy-MM-dd').format(DateFormat(pattern).parse(value));
    } catch (_) {}
  }
  return null;
}

String _normalizeTime(String? raw) {
  return (raw ?? '')
      .toLowerCase()
      .replaceAll('–', '-')
      .replaceAll('—', '-')
      .replaceAll(RegExp(r'\s+'), '');
}
