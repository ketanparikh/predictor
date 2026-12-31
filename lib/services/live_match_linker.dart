import 'package:intl/intl.dart';

import '../models/live_score.dart';
import '../utils/jcpl_match_ids.dart';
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
    if (!matchHasTeams(score.team1, score.team2, fixture.team1, fixture.team2)) {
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

bool _slotConflicts(LiveFixtureRef fixture, LiveScore score) {
  final fixtureDate = _normalizeDate(fixture.date);
  final scoreDate = _normalizeDate(score.dayName);
  if (fixtureDate != null && scoreDate != null && fixtureDate != scoreDate) {
    return true;
  }
  final fixtureTime = _normalizeTime(fixture.time);
  final scoreTime = _normalizeTime(score.matchTime);
  return fixtureTime.isNotEmpty &&
      scoreTime.isNotEmpty &&
      fixtureTime != scoreTime;
}

bool _sameSlot(LiveFixtureRef fixture, LiveScore score) {
  final fixtureDate = _normalizeDate(fixture.date);
  final scoreDate = _normalizeDate(score.dayName);
  if (fixtureDate != null && scoreDate != null && fixtureDate != scoreDate) {
    return false;
  }
  final fixtureTime = _normalizeTime(fixture.time);
  final scoreTime = _normalizeTime(score.matchTime);
  if (fixtureTime.isNotEmpty &&
      scoreTime.isNotEmpty &&
      fixtureTime != scoreTime) {
    return false;
  }
  return (fixtureDate != null && scoreDate != null) ||
      (fixtureTime.isNotEmpty && scoreTime.isNotEmpty);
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
