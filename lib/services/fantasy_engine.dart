import '../models/fantasy.dart';
import '../models/fantasy_scoring_rules.dart';
import '../models/live_score.dart';
import '../models/team.dart';
import '../utils/jcpl_team_names.dart';
import 'team_roster_service.dart';

class FantasyEngine {
  static const squadSize = 8;
  static const maxFromTeam = 4;

  static String playerKey(String name) => name
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');

  static bool samePlayer(String a, String b) {
    final left = playerKey(a);
    final right = playerKey(b);
    return left.isNotEmpty && left == right;
  }

  static List<String> namesOnScorecard(LiveScore score, String team) {
    final names = <String>[];
    void add(String name) {
      final trimmed = name.trim();
      if (trimmed.isEmpty) return;
      if (names.any((existing) => samePlayer(existing, trimmed))) return;
      names.add(trimmed);
    }

    bool sameSide(String value) =>
        JcplTeamNames.same(value, team) ||
        value.trim().toLowerCase() == team.trim().toLowerCase();

    if (sameSide(score.team1)) {
      for (final name in score.team1Squad) {
        add(name);
      }
    }
    if (sameSide(score.team2)) {
      for (final name in score.team2Squad) {
        add(name);
      }
    }
    for (final innings in score.innings) {
      if (sameSide(innings.battingTeam)) {
        for (final batter in innings.batters) {
          add(batter.name);
        }
      }
      if (sameSide(innings.bowlingTeam)) {
        for (final bowler in innings.bowlers) {
          add(bowler.name);
        }
      }
    }
    return names;
  }

  static bool isPlaceholderName(String name) =>
      TeamRosterService.isPlaceholderName(name);

  static List<FantasyPlayer> poolFor({
    required String team1,
    required String team2,
    required TeamRosterService roster,
    List<Team> auctionTeams = const [],
    List<String> team1Squad = const [],
    List<String> team2Squad = const [],
    String? category,
  }) {
    final players = <FantasyPlayer>[];
    void addTeam(String team, List<String> extra) {
      final names = [
        ...roster.playersFor(
          team,
          auctionTeams: auctionTeams,
          category: category,
        ),
        ...extra,
      ];
      for (final name in names) {
        final trimmed = name.trim();
        if (trimmed.isEmpty || isPlaceholderName(trimmed)) continue;
        if (players.any((p) => samePlayer(p.name, trimmed))) {
          continue;
        }
        players.add(FantasyPlayer(
          name: trimmed,
          team: team,
        ));
      }
    }

    addTeam(team1, team1Squad);
    addTeam(team2, team2Squad);
    players.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return players;
  }

  static String? validate(FantasyEntry entry) {
    if (entry.players.length != squadSize) {
      return 'Pick exactly $squadSize players';
    }
    final names = <String>{};
    for (final player in entry.players) {
      if (!names.add(player.name.toLowerCase())) {
        return 'Each player can be picked only once';
      }
    }
    final byTeam = <String, int>{};
    for (final player in entry.players) {
      byTeam[player.team] = (byTeam[player.team] ?? 0) + 1;
    }
    if (byTeam.values.any((count) => count > maxFromTeam)) {
      return 'Maximum $maxFromTeam players from one team';
    }
    if (entry.captain.trim().isEmpty) {
      return 'Pick a captain';
    }
    if (entry.viceCaptain.trim().isEmpty) {
      return 'Pick a vice-captain';
    }
    if (samePlayer(entry.captain, entry.viceCaptain)) {
      return 'Captain and vice-captain must be different players';
    }
    final picked = entry.players.map((player) => player.name);
    if (!picked.any((name) => samePlayer(name, entry.captain))) {
      return 'Captain must be one of your 8 players';
    }
    if (!picked.any((name) => samePlayer(name, entry.viceCaptain))) {
      return 'Vice-captain must be one of your 8 players';
    }
    return null;
  }

  static FantasyResult score(
    LiveScore score,
    FantasyEntry entry, {
    FantasyScoringRules rules = FantasyScoringRules.defaults,
  }) {
    final raw = <String, double>{};
    final notes = <String, List<String>>{};

    void add(String player, double pts, String why) {
      final name = player.trim();
      if (name.isEmpty || pts == 0) return;
      raw[name] = (raw[name] ?? 0) + pts;
      notes.putIfAbsent(name, () => []).add(why);
    }

    final catches = <String, int>{};
    final stumpings = <String, int>{};
    final runOuts = <String, int>{};

    void creditFielding(String player, String kind) {
      final name = player.trim();
      if (name.isEmpty) return;
      switch (kind) {
        case 'caught':
          catches[name] = (catches[name] ?? 0) + 1;
          break;
        case 'stumped':
          stumpings[name] = (stumpings[name] ?? 0) + 1;
          break;
        case 'runOut':
          runOuts[name] = (runOuts[name] ?? 0) + 1;
          break;
      }
    }

    for (final innings in score.innings) {
      for (final batter in innings.batters) {
        if (batter.balls == 0 && batter.runs == 0 && !batter.out) continue;
        if (batter.runs != 0) {
          add(
            batter.name,
            batter.runs * rules.run,
            '${batter.runs} runs',
          );
        }
        if (batter.runs >= 10) add(batter.name, rules.milestone10, '10 runs');
        if (batter.runs >= 20) add(batter.name, rules.milestone20, '20 runs');
        if (batter.runs >= 30) add(batter.name, rules.milestone30, '30 runs');
        if (batter.runs >= 50) add(batter.name, rules.milestone50, 'Half century');
        if (batter.out && batter.runs == 0) {
          add(batter.name, rules.duck, 'Duck');
        }
      }

      var dotsFromEvents = false;
      for (final event in innings.events) {
        if (event.legalBall && event.kind == 'legal' && event.runs == 0) {
          dotsFromEvents = true;
          add(event.bowler ?? innings.currentBowler, rules.dotBall, 'Dot ball');
        }
        final fielder = (event.fielder ?? '').trim();
        final kind = _wicketKind(event.wicket);
        if (fielder.isNotEmpty && kind != null) {
          creditFielding(fielder, kind);
        }
      }

      for (final bowler in innings.bowlers) {
        if (bowler.balls == 0 && bowler.wickets == 0 && bowler.maidens == 0) {
          continue;
        }
        if (bowler.wickets > 0) {
          add(
            bowler.name,
            bowler.wickets * rules.wicket,
            '${bowler.wickets} wickets',
          );
        }
        if (bowler.wickets >= 2) add(bowler.name, rules.wicket2, '2 wickets');
        if (bowler.wickets >= 3) add(bowler.name, rules.wicket3, '3 wickets');
        if (bowler.wickets >= 4) add(bowler.name, rules.wicket4, '4 wickets');
        if (bowler.wickets >= 5) add(bowler.name, rules.wicket5, '5 wickets');
        if (bowler.maidens > 0) {
          add(
            bowler.name,
            bowler.maidens * rules.maiden,
            '${bowler.maidens} maidens',
          );
        }
      }

      if (!dotsFromEvents) {
        // Scorecards without ball events cannot award dot-ball points.
      }

      final fieldingFromEvents = innings.events.any(
        (event) =>
            (event.fielder ?? '').trim().isNotEmpty &&
            _wicketKind(event.wicket) != null,
      );
      if (!fieldingFromEvents) {
        for (final batter in innings.batters) {
          final parsed = _fieldingFromDismissal(batter.dismissal);
          if (parsed == null) continue;
          creditFielding(parsed.$1, parsed.$2);
        }
      }
    }

    for (final entry in catches.entries) {
      add(entry.key, entry.value * rules.catchPoints, '${entry.value} catches');
      if (entry.value >= 3) add(entry.key, rules.catch3Bonus, '3 catches bonus');
    }
    for (final entry in stumpings.entries) {
      add(entry.key, entry.value * rules.stumping, '${entry.value} stumpings');
    }
    for (final entry in runOuts.entries) {
      add(entry.key, entry.value * rules.runOut, '${entry.value} run outs');
    }

    FantasyPoints forPlayer(FantasyPlayer player) {
      var pts = 0.0;
      final breakdown = <String>[];
      for (final scored in raw.entries) {
        if (!samePlayer(scored.key, player.name)) continue;
        pts += scored.value;
        breakdown.addAll(notes[scored.key] ?? const []);
      }
      return FantasyPoints(
        player: player.name,
        points: pts,
        breakdown: breakdown,
      );
    }

    final byPlayer = <String, FantasyPoints>{};
    var total = 0.0;
    for (final player in entry.players) {
      final base = forPlayer(player);
      var pts = base.points;
      final breakdown = [...base.breakdown];
      if (entry.captain.trim().isNotEmpty &&
          samePlayer(player.name, entry.captain)) {
        pts *= rules.captainMultiplier;
        breakdown.add('Captain ${_multiplierLabel(rules.captainMultiplier)}');
      } else if (entry.viceCaptain.trim().isNotEmpty &&
          samePlayer(player.name, entry.viceCaptain)) {
        pts *= rules.viceCaptainMultiplier;
        breakdown.add(
          'Vice-captain ${_multiplierLabel(rules.viceCaptainMultiplier)}',
        );
      }
      byPlayer[player.name] = FantasyPoints(
        player: player.name,
        points: pts,
        breakdown: breakdown,
      );
      total += pts;
    }
    return FantasyResult(total: total, byPlayer: byPlayer);
  }

  static String _multiplierLabel(double value) {
    final text = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toString();
    return '${text}x';
  }

  static String? _wicketKind(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final value = raw.toLowerCase().replaceAll(' ', '');
    if (value.contains('catch') || value == 'caught' || value == 'c') {
      return 'caught';
    }
    if (value.contains('stump')) return 'stumped';
    if (value.contains('runout')) return 'runOut';
    return null;
  }

  static (String, String)? _fieldingFromDismissal(String? dismissal) {
    if (dismissal == null || dismissal.trim().isEmpty) return null;
    final text = dismissal.trim();
    final caught = RegExp(
      r'^c\s+(.+?)\s+b\s+',
      caseSensitive: false,
    ).firstMatch(text);
    if (caught != null) return (caught.group(1)!.trim(), 'caught');
    final caughtBowled = RegExp(
      r'^c\s*&\s*b\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (caughtBowled != null) {
      return (caughtBowled.group(1)!.trim(), 'caught');
    }
    final stumped = RegExp(
      r'^st\s+(.+?)\s+b\s+',
      caseSensitive: false,
    ).firstMatch(text);
    if (stumped != null) return (stumped.group(1)!.trim(), 'stumped');
    final runOut = RegExp(
      r'run\s*out\s*\((.+?)\)|run\s*out\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (runOut != null) {
      final fielders = (runOut.group(1) ?? runOut.group(2) ?? '').trim();
      final first = fielders.split(RegExp(r'\s*/\s*|\s+and\s+')).first.trim();
      if (first.isNotEmpty) return (first, 'runOut');
    }
    return null;
  }
}
