import '../models/live_score.dart';
import '../utils/match_teams.dart';
import 'live_match_linker.dart';

class PointsTableCalculator {
  static Map<String, List<Map<String, dynamic>>> merge({
    required Map<String, List<Map<String, dynamic>>> seedByCategory,
    required Iterable<LiveScore> scores,
    Map<String, List<LiveFixtureRef>>? leagueFixtures,
  }) {
    final completed = scores.where(_isCountable).toList();
    final out = <String, List<Map<String, dynamic>>>{};

    for (final entry in seedByCategory.entries) {
      final teams = entry.value.map((t) {
        final copy = Map<String, dynamic>.from(t);
        copy['played'] = 0;
        copy['won'] = 0;
        copy['lost'] = 0;
        copy['points'] = 0;
        copy['nrr'] = 0.0;
        return copy;
      }).toList();
      _applyScores(
        teams,
        _leagueScores(
          categoryId: entry.key,
          teams: teams,
          scores: completed,
          fixtures: leagueFixtures?[entry.key],
        ),
      );
      sortTeams(entry.key, teams);
      out[entry.key] = teams;
    }
    return out;
  }

  static List<LiveScore> _leagueScores({
    required String categoryId,
    required List<Map<String, dynamic>> teams,
    required List<LiveScore> scores,
    List<LiveFixtureRef>? fixtures,
  }) {
    if (fixtures == null) return scores;
    final scoreMap = {for (final score in scores) score.matchId: score};
    final linked = linkLiveScores(fixtures, scoreMap);
    final used = <String>{};
    final selected = <LiveScore>[];
    final quotas = <String, int>{};
    for (final fixture in fixtures) {
      final key = _pairKey(fixture.team1, fixture.team2);
      quotas[key] = (quotas[key] ?? 0) + 1;
    }
    for (final fixture in fixtures) {
      final score = linked[fixture.id];
      if (score == null || used.contains(score.matchId)) continue;
      selected.add(score);
      used.add(score.matchId);
      final key = _pairKey(fixture.team1, fixture.team2);
      quotas[key] = (quotas[key] ?? 1) - 1;
    }
    for (final score in scores) {
      if (used.contains(score.matchId)) continue;
      if (_findTeam(teams, score.team1) == null ||
          _findTeam(teams, score.team2) == null) {
        continue;
      }
      if (categoryId == 'mens' &&
          _groupOf(teams, score.team1) != _groupOf(teams, score.team2)) {
        continue;
      }
      final key = _pairKey(score.team1, score.team2);
      if ((quotas[key] ?? 0) <= 0) continue;
      selected.add(score);
      used.add(score.matchId);
      quotas[key] = (quotas[key] ?? 1) - 1;
    }
    return selected;
  }

  static String _pairKey(String team1, String team2) {
    final keys = [canonicalTeamKey(team1), canonicalTeamKey(team2)]..sort();
    return keys.join('|');
  }

  static String _groupOf(List<Map<String, dynamic>> teams, String name) {
    final team = _findTeam(teams, name);
    return '${team?.team['group'] ?? ''}'.toUpperCase();
  }

  static bool countsTowardTable(LiveScore score) {
    if (score.status != 'completed') return false;
    final first = score.inningsNumber(1);
    final second = score.inningsNumber(2);
    return first != null && second != null;
  }

  static bool _isCountable(LiveScore score) => countsTowardTable(score);

  static void _applyScores(
    List<Map<String, dynamic>> teams,
    List<LiveScore> scores,
  ) {
    for (final score in scores) {
      final home = _findTeam(teams, score.team1);
      final away = _findTeam(teams, score.team2);
      if (home == null || away == null) continue;

      final first = score.inningsNumber(1)!;
      final second = score.inningsNumber(2)!;
      final maxOvers = score.maxOvers <= 0 ? 20 : score.maxOvers;
      final maxWickets = score.maxWickets <= 0 ? 10 : score.maxWickets;
      final firstTeam = _accFor(first.battingTeam, home, away);
      final secondTeam = firstTeam == home ? away : home;

      _addMatch(home);
      _addMatch(away);

      if (second.runs > first.runs) {
        _addWin(secondTeam);
        _addLoss(firstTeam);
      } else if (second.runs < first.runs) {
        _addWin(firstTeam);
        _addLoss(secondTeam);
      } else {
        _addTie(home);
        _addTie(away);
      }

      _addInningsNrr(home, away, first, maxOvers, maxWickets);
      _addInningsNrr(home, away, second, maxOvers, maxWickets);
    }

    for (final team in teams) {
      final oversFor = (team['_oversFor'] as num?)?.toDouble() ?? 0;
      final oversAgainst = (team['_oversAgainst'] as num?)?.toDouble() ?? 0;
      if (oversFor > 0 && oversAgainst > 0) {
        final runsFor = (team['_runsFor'] as num?)?.toDouble() ?? 0;
        final runsAgainst = (team['_runsAgainst'] as num?)?.toDouble() ?? 0;
        team['nrr'] = (runsFor / oversFor) - (runsAgainst / oversAgainst);
      }
      team.remove('_runsFor');
      team.remove('_oversFor');
      team.remove('_runsAgainst');
      team.remove('_oversAgainst');
    }
  }

  static _Acc? _findTeam(List<Map<String, dynamic>> teams, String name) {
    final key = _norm(name);
    for (final team in teams) {
      if (_norm('${team['name']}') == key) return _Acc(team);
    }
    for (final team in teams) {
      final teamKey = _norm('${team['name']}');
      if (teamKey.isEmpty || key.isEmpty) continue;
      if (key.contains(teamKey) || teamKey.contains(key)) return _Acc(team);
    }
    return null;
  }

  static String _norm(String value) => canonicalTeamKey(value);

  static void _addMatch(_Acc team) {
    team.team['played'] = (team.team['played'] as num? ?? 0).toInt() + 1;
  }

  static void _addWin(_Acc team) {
    team.team['won'] = (team.team['won'] as num? ?? 0).toInt() + 1;
    team.team['points'] = (team.team['points'] as num? ?? 0).toInt() + 2;
  }

  static void _addLoss(_Acc team) {
    team.team['lost'] = (team.team['lost'] as num? ?? 0).toInt() + 1;
  }

  static void _addTie(_Acc team) {
    team.team['points'] = (team.team['points'] as num? ?? 0).toInt() + 1;
  }

  static void _addInningsNrr(
    _Acc home,
    _Acc away,
    Innings innings,
    int maxOvers,
    int maxWickets,
  ) {
    final batting = _accFor(innings.battingTeam, home, away);
    final bowling = batting == home ? away : home;
    final overs = _nrrOvers(innings, maxOvers, maxWickets);
    if (overs <= 0) return;
    batting.addFor(innings.runs.toDouble(), overs);
    bowling.addAgainst(innings.runs.toDouble(), overs);
  }

  static _Acc _accFor(String battingTeam, _Acc home, _Acc away) {
    final key = _norm(battingTeam);
    final homeKey = _norm('${home.team['name']}');
    if (key == homeKey || key.contains(homeKey) || homeKey.contains(key)) {
      return home;
    }
    return away;
  }

  static double _nrrOvers(Innings innings, int maxOvers, int maxWickets) {
    if (innings.wickets >= maxWickets) return maxOvers.toDouble();
    return innings.legalBalls / 6.0;
  }

  static void sortTeams(String categoryId, List<Map<String, dynamic>> teams) {
    int compare(Map<String, dynamic> a, Map<String, dynamic> b) {
      final pointsA = (a['points'] ?? ((a['won'] ?? 0) * 2)) as num;
      final pointsB = (b['points'] ?? ((b['won'] ?? 0) * 2)) as num;
      if (pointsA != pointsB) return pointsB.compareTo(pointsA);
      final nrrA = (a['nrr'] ?? 0.0) as num;
      final nrrB = (b['nrr'] ?? 0.0) as num;
      return nrrB.compareTo(nrrA);
    }

    if (categoryId == 'mens') {
      final groupA = teams
          .where((t) => (t['group'] ?? '').toString().toUpperCase() == 'A')
          .toList()
        ..sort(compare);
      final groupB = teams
          .where((t) => (t['group'] ?? '').toString().toUpperCase() == 'B')
          .toList()
        ..sort(compare);
      teams
        ..clear()
        ..addAll(groupA)
        ..addAll(groupB);
      return;
    }
    teams.sort(compare);
  }
}

class _Acc {
  final Map<String, dynamic> team;
  _Acc(this.team);

  void addFor(double runs, double overs) {
    team['_runsFor'] = ((team['_runsFor'] as num?)?.toDouble() ?? 0) + runs;
    team['_oversFor'] = ((team['_oversFor'] as num?)?.toDouble() ?? 0) + overs;
  }

  void addAgainst(double runs, double overs) {
    team['_runsAgainst'] =
        ((team['_runsAgainst'] as num?)?.toDouble() ?? 0) + runs;
    team['_oversAgainst'] =
        ((team['_oversAgainst'] as num?)?.toDouble() ?? 0) + overs;
  }
}
