import '../models/live_score.dart';
import '../models/player_stats.dart';

/// Season totals taken only from live scorecards. Prior-season numbers on the
/// registration roster are cleared until a match records them.
class SeasonLiveStats {
  SeasonLiveStats._();

  /// Live scores before this date are earlier seasons, not JCPL 4.
  static final DateTime seasonStarts = DateTime.utc(2026, 12, 1);

  static List<PlayerStats> apply(
    List<PlayerStats> roster,
    Iterable<LiveScore> scores,
  ) {
    final byKey = <String, PlayerStats>{};
    final ambiguous = <String>{};
    for (final player in roster) {
      final key = statNameKey(player.name);
      if (key.isEmpty || ambiguous.contains(key)) continue;
      if (byKey.containsKey(key)) {
        byKey.remove(key);
        ambiguous.add(key);
      } else {
        byKey[key] = player;
      }
    }

    final totals = <PlayerStats, _Acc>{
      for (final player in roster) player: _Acc(),
    };

    PlayerStats? resolve(String raw) {
      final key = statNameKey(raw);
      if (key.isEmpty) return null;
      final exact = byKey[key];
      if (exact != null) return exact;
      if (key.length < 3) return null;
      final hits = <PlayerStats>[];
      for (final entry in byKey.entries) {
        if (entry.key.startsWith('$key ') || key.startsWith('${entry.key} ')) {
          hits.add(entry.value);
        }
      }
      return hits.length == 1 ? hits.first : null;
    }

    for (final score in scores) {
      if (!score.hasStarted || !countsForSeason(score)) continue;
      final seen = <PlayerStats>{};
      void mark(PlayerStats? player) {
        if (player == null || !seen.add(player)) return;
        totals[player]?.matches += 1;
      }

      for (final name in [...score.team1Squad, ...score.team2Squad]) {
        mark(resolve(name));
      }
      for (final innings in score.innings) {
        for (final batter in innings.batters) {
          final player = resolve(batter.name);
          if (player == null) continue;
          mark(player);
          final faced = batter.runs > 0 ||
              batter.balls > 0 ||
              batter.fours > 0 ||
              batter.sixes > 0 ||
              batter.out;
          if (!faced) continue;
          final acc = totals[player]!;
          acc.batInnings += 1;
          acc.runs += batter.runs;
          acc.balls += batter.balls;
          acc.fours += batter.fours;
          acc.sixes += batter.sixes;
          if (!batter.out) acc.notOut += 1;
          if (batter.out && batter.runs == 0) acc.ducks += 1;
          if (batter.runs >= 100) {
            acc.hundreds += 1;
          } else if (batter.runs >= 50) {
            acc.fifties += 1;
          } else if (batter.runs >= 30) {
            acc.thirties += 1;
          }
          if (batter.runs > acc.highRuns ||
              (batter.runs == acc.highRuns && !batter.out && acc.highOut)) {
            acc.highRuns = batter.runs;
            acc.highOut = batter.out;
          }
        }
        for (final bowler in innings.bowlers) {
          final player = resolve(bowler.name);
          if (player == null) continue;
          final bowled = bowler.balls > 0 || bowler.wickets > 0 || bowler.runs > 0;
          if (!bowled) continue;
          mark(player);
          final acc = totals[player]!;
          acc.bowlInnings += 1;
          acc.bowlBalls += bowler.balls;
          acc.maidens += bowler.maidens;
          acc.bowlRuns += bowler.runs;
          acc.wickets += bowler.wickets;
          acc.wides += bowler.wides;
          acc.noBalls += bowler.noBalls;
          if (bowler.wickets >= 5) {
            acc.fiveWickets += 1;
          } else if (bowler.wickets >= 3) {
            acc.threeWickets += 1;
          }
          if (bowler.wickets > acc.bestWickets ||
              (bowler.wickets == acc.bestWickets && bowler.runs < acc.bestRuns)) {
            acc.bestWickets = bowler.wickets;
            acc.bestRuns = bowler.runs;
          }
        }
        for (final event in innings.events) {
          if (!event.legalBall || event.kind != 'legal' || event.runs != 0) {
            continue;
          }
          if (event.wicket != null && event.wicket!.isNotEmpty) continue;
          final bowler = resolve(event.bowler ?? innings.currentBowler);
          totals[bowler]?.dots += 1;
        }
        for (final event in innings.events) {
          final kind = event.wicket;
          if (kind == null || kind.isEmpty) continue;
          if (kind == 'caught') {
            final fielder = (event.fielder ?? '').trim().isEmpty
                ? event.bowler
                : event.fielder;
            final player = resolve(fielder ?? '');
            mark(player);
            totals[player]?.catches += 1;
          } else if (kind == 'stumped') {
            final player = resolve(event.fielder ?? '');
            mark(player);
            totals[player]?.stumpings += 1;
          } else if (kind == 'runOut') {
            final player = resolve(event.fielder ?? '');
            mark(player);
            totals[player]?.runOuts += 1;
          }
        }
      }
    }

    return [
      for (final player in roster)
        _record(player, totals[player] ?? _Acc()),
    ];
  }

  static PlayerStats _record(PlayerStats player, _Acc acc) {
    final outs = acc.batInnings - acc.notOut;
    final avg = outs > 0 ? _round(acc.runs / outs) : null;
    final sr = acc.balls > 0 ? _round(acc.runs * 100 / acc.balls) : null;
    final economy =
        acc.bowlBalls > 0 ? _round(cricketRate(acc.bowlRuns, acc.bowlBalls)) : null;
    final bowlAvg = acc.wickets > 0 ? _round(acc.bowlRuns / acc.wickets) : null;
    final bowlSr =
        acc.wickets > 0 ? _round(acc.bowlBalls / acc.wickets) : null;
    return player.withRecord(
      matches: acc.matches,
      batting: BattingStats(
        innings: acc.batInnings,
        notOut: acc.notOut,
        runs: acc.runs,
        highScore: acc.highRuns < 0
            ? ''
            : '${acc.highRuns}${acc.highOut ? '' : '*'}',
        avg: avg,
        sr: sr,
        thirties: acc.thirties,
        fifties: acc.fifties,
        hundreds: acc.hundreds,
        fours: acc.fours,
        sixes: acc.sixes,
        ducks: acc.ducks,
        won: 0,
        loss: 0,
      ),
      bowling: BowlingStats(
        innings: acc.bowlInnings,
        overs: acc.bowlInnings == 0 ? '' : cricketOvers(acc.bowlBalls),
        maidens: acc.maidens,
        wickets: acc.wickets,
        runs: acc.bowlRuns,
        best: acc.bestWickets < 0 ? '' : '${acc.bestWickets}/${acc.bestRuns}',
        threeWickets: acc.threeWickets,
        fiveWickets: acc.fiveWickets,
        economy: economy,
        sr: bowlSr,
        avg: bowlAvg,
        wides: acc.wides,
        noBalls: acc.noBalls,
        dots: acc.dots,
        fours: 0,
        sixes: 0,
      ),
      fielding: FieldingStats(
        catches: acc.catches,
        caughtBehind: 0,
        runOuts: acc.runOuts,
        stumpings: acc.stumpings,
        assistedRunOuts: 0,
      ),
    );
  }

  static num _round(num value) => (value * 100).round() / 100;

  /// Dated fixtures before [seasonStarts] stay out. A score with no match date
  /// still counts, so a new weekend or CricHeroes card is included.
  static bool countsForSeason(LiveScore score) {
    final date = _matchDate(score);
    if (date == null) return true;
    return !date.isBefore(seasonStarts);
  }

  static DateTime? _matchDate(LiveScore score) {
    final fromId = RegExp(r'match_(\d{4})_(\d{2})_(\d{2})').firstMatch(score.matchId);
    if (fromId != null) {
      return DateTime.utc(
        int.parse(fromId.group(1)!),
        int.parse(fromId.group(2)!),
        int.parse(fromId.group(3)!),
      );
    }
    return _parseDay(score.dayName);
  }

  static DateTime? _parseDay(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final iso = RegExp(r'(\d{4})-(\d{2})-(\d{2})').firstMatch(raw);
    if (iso != null) {
      return DateTime.utc(
        int.parse(iso.group(1)!),
        int.parse(iso.group(2)!),
        int.parse(iso.group(3)!),
      );
    }
    final named = RegExp(r'([A-Za-z]+)\s+(\d{1,2}),?\s+(\d{4})').firstMatch(raw);
    if (named == null) return null;
    const months = {
      'jan': 1,
      'feb': 2,
      'mar': 3,
      'apr': 4,
      'may': 5,
      'jun': 6,
      'jul': 7,
      'aug': 8,
      'sep': 9,
      'oct': 10,
      'nov': 11,
      'dec': 12,
    };
    final month = months[named.group(1)!.toLowerCase().substring(0, 3)];
    if (month == null) return null;
    return DateTime.utc(
      int.parse(named.group(3)!),
      month,
      int.parse(named.group(2)!),
    );
  }
}

class _Acc {
  int matches = 0;
  int batInnings = 0;
  int notOut = 0;
  int runs = 0;
  int balls = 0;
  int fours = 0;
  int sixes = 0;
  int ducks = 0;
  int thirties = 0;
  int fifties = 0;
  int hundreds = 0;
  int highRuns = -1;
  bool highOut = true;
  int bowlInnings = 0;
  int bowlBalls = 0;
  int maidens = 0;
  int bowlRuns = 0;
  int wickets = 0;
  int wides = 0;
  int noBalls = 0;
  int dots = 0;
  int threeWickets = 0;
  int fiveWickets = 0;
  int bestWickets = -1;
  int bestRuns = 1 << 30;
  int catches = 0;
  int stumpings = 0;
  int runOuts = 0;
}

String statNameKey(String name) {
  return name
      .toLowerCase()
      .replaceAll(RegExp(r'\((c|wk|vc)\)'), ' ')
      .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
