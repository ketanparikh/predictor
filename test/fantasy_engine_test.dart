import 'package:cricket_predictor/models/fantasy.dart';
import 'package:cricket_predictor/models/fantasy_scoring_rules.dart';
import 'package:cricket_predictor/models/live_score.dart';
import 'package:cricket_predictor/services/fantasy_engine.dart';
import 'package:flutter_test/flutter_test.dart';

FantasyPlayer _player(String name, String team) =>
    FantasyPlayer(name: name, team: team);

void main() {
  test('fantasy team needs 8 players and at most 4 from one side', () {
    final valid = FantasyEntry(
      userId: 'u1',
      userName: 'A',
      matchId: 'match_mens_1',
      players: [
        _player('A1', 'Team A'),
        _player('A2', 'Team A'),
        _player('A3', 'Team A'),
        _player('A4', 'Team A'),
        _player('B1', 'Team B'),
        _player('B2', 'Team B'),
        _player('B3', 'Team B'),
        _player('B4', 'Team B'),
      ],
      captain: 'A1',
      viceCaptain: 'B1',
    );
    expect(FantasyEngine.validate(valid), isNull);
    expect(
      FantasyEngine.validate(valid.copyWith(captain: '', viceCaptain: 'B1')),
      'Pick a captain',
    );

    final tooMany = valid.copyWith(
      players: [
        _player('A1', 'Team A'),
        _player('A2', 'Team A'),
        _player('A3', 'Team A'),
        _player('A4', 'Team A'),
        _player('A5', 'Team A'),
        _player('B1', 'Team B'),
        _player('B2', 'Team B'),
        _player('B3', 'Team B'),
      ],
    );
    expect(
      FantasyEngine.validate(tooMany),
      'Maximum 4 players from one team',
    );
  });

  test('fantasy scoring uses the published batting, bowling, and fielding rules', () {
    const score = LiveScore(
      matchId: 'match_mens_1',
      team1: 'Team A',
      team2: 'Team B',
      status: 'live',
      innings: [
        Innings(
          number: 1,
          battingTeam: 'Team A',
          bowlingTeam: 'Team B',
          openingStriker: 'A1',
          openingNonStriker: 'A2',
          openingBowler: 'B1',
          batters: [
            BatterInnings(
              name: 'A1',
              runs: 32,
              balls: 20,
              fours: 3,
              sixes: 1,
            ),
            BatterInnings(
              name: 'A2',
              runs: 0,
              balls: 2,
              out: true,
              dismissal: 'c B2 b B1',
            ),
          ],
          bowlers: [
            BowlerSpell(
              name: 'B1',
              balls: 12,
              maidens: 1,
              runs: 8,
              wickets: 2,
            ),
          ],
          events: [
            BallEvent(kind: 'legal', runs: 0, bowler: 'B1', batsman: 'A1'),
            BallEvent(kind: 'legal', runs: 0, bowler: 'B1', batsman: 'A1'),
            BallEvent(
              kind: 'legal',
              runs: 0,
              bowler: 'B1',
              batsman: 'A2',
              wicket: 'caught',
              fielder: 'B2',
            ),
          ],
        ),
        Innings(
          number: 2,
          battingTeam: 'Team B',
          bowlingTeam: 'Team A',
          openingStriker: 'B1',
          openingNonStriker: 'B2',
          openingBowler: 'A1',
          batters: [
            BatterInnings(
              name: 'B3',
              runs: 0,
              balls: 1,
              out: true,
              dismissal: 'run out (A3)',
            ),
            BatterInnings(
              name: 'B4',
              runs: 1,
              balls: 1,
              out: true,
              dismissal: 'st B2 b A1',
            ),
          ],
        ),
      ],
    );

    final entry = FantasyEntry(
      userId: 'u1',
      userName: 'A',
      matchId: 'match_mens_1',
      players: [
        _player('A1', 'Team A'),
        _player('A2', 'Team A'),
        _player('A3', 'Team A'),
        _player('A4', 'Team A'),
        _player('B1', 'Team B'),
        _player('B2', 'Team B'),
        _player('B3', 'Team B'),
        _player('B4', 'Team B'),
      ],
    );

    final result = FantasyEngine.score(score, entry);
    // 32 runs, including fours and sixes, plus 10/20/30 milestones
    expect(result.byPlayer['A1']!.points, 32 + 4 + 8 + 12);
    expect(result.byPlayer['A2']!.points, -2);
    // 2 wickets*20 + 2-wicket bonus + 1 maiden*12 + 3 dots
    expect(result.byPlayer['B1']!.points, 40 + 2 + 12 + 3);
    // catch + stumping
    expect(result.byPlayer['B2']!.points, 8 + 12);
    expect(result.byPlayer['A3']!.points, 12);
    expect(result.byPlayer['B3']!.points, -2);
    expect(result.byPlayer['B4']!.points, 1);
    expect(result.total, 56 - 2 + 57 + 20 + 12 - 2 + 1);
  });

  test('fantasy points follow later live scorecard updates', () {
    LiveScore card({required int runs, required int wickets}) {
      return LiveScore(
        matchId: 'match_mens_1',
        team1: 'Team A',
        team2: 'Team B',
        status: 'live',
        innings: [
          Innings(
            number: 1,
            battingTeam: 'Team A',
            bowlingTeam: 'Team B',
            openingStriker: 'A1',
            openingNonStriker: 'A2',
            openingBowler: 'B1',
            batters: [
              BatterInnings(name: 'A1', runs: runs, balls: 12),
            ],
            bowlers: [
              BowlerSpell(name: 'B1', balls: 12, wickets: wickets, runs: 8),
            ],
          ),
        ],
      );
    }

    final entry = FantasyEntry(
      userId: 'u1',
      userName: 'A',
      matchId: 'match_mens_1',
      players: [
        _player('A1', 'Team A'),
        _player('A2', 'Team A'),
        _player('A3', 'Team A'),
        _player('A4', 'Team A'),
        _player('B1', 'Team B'),
        _player('B2', 'Team B'),
        _player('B3', 'Team B'),
        _player('B4', 'Team B'),
      ],
    );

    final early = FantasyEngine.score(card(runs: 8, wickets: 0), entry);
    final later = FantasyEngine.score(card(runs: 24, wickets: 2), entry);
    expect(early.byPlayer['A1']!.points, 8);
    expect(later.byPlayer['A1']!.points, 24 + 4 + 8);
    expect(later.byPlayer['B1']!.points, 40 + 2);
    expect(later.total, greaterThan(early.total));
  });

  test('fantasy scoring matches scorecard names to picked players', () {
    const score = LiveScore(
      matchId: 'ch-1',
      team1: 'Team A',
      team2: 'Team B',
      status: 'live',
      source: 'cricheroes',
      innings: [
        Innings(
          number: 1,
          battingTeam: 'Team A',
          bowlingTeam: 'Team B',
          openingStriker: 'Rahul Sharma',
          openingNonStriker: 'A2',
          openingBowler: 'B1',
          batters: [
            BatterInnings(name: 'Rahul  Sharma', runs: 16, balls: 10),
          ],
        ),
      ],
    );
    final entry = FantasyEntry(
      userId: 'u1',
      userName: 'A',
      matchId: 'match_mens_1',
      players: [
        _player('Rahul Sharma', 'Team A'),
        _player('A2', 'Team A'),
        _player('A3', 'Team A'),
        _player('A4', 'Team A'),
        _player('B1', 'Team B'),
        _player('B2', 'Team B'),
        _player('B3', 'Team B'),
        _player('B4', 'Team B'),
      ],
    );

    final result = FantasyEngine.score(score, entry);
    expect(result.byPlayer['Rahul Sharma']!.points, 16 + 4);
    expect(
      FantasyEngine.namesOnScorecard(score, 'Team A'),
      contains('Rahul  Sharma'),
    );
  });

  test('fantasy scoring uses admin-updated point values', () {
    const score = LiveScore(
      matchId: 'match_mens_1',
      team1: 'Team A',
      team2: 'Team B',
      status: 'live',
      innings: [
        Innings(
          number: 1,
          battingTeam: 'Team A',
          bowlingTeam: 'Team B',
          openingStriker: 'A1',
          openingNonStriker: 'A2',
          openingBowler: 'B1',
          batters: [
            BatterInnings(name: 'A1', runs: 10, balls: 8),
          ],
        ),
      ],
    );
    final entry = FantasyEntry(
      userId: 'u1',
      userName: 'A',
      matchId: 'match_mens_1',
      players: [
        _player('A1', 'Team A'),
        _player('A2', 'Team A'),
        _player('A3', 'Team A'),
        _player('A4', 'Team A'),
        _player('B1', 'Team B'),
        _player('B2', 'Team B'),
        _player('B3', 'Team B'),
        _player('B4', 'Team B'),
      ],
    );

    const rules = FantasyScoringRules(run: 2, milestone10: 10);
    final result = FantasyEngine.score(score, entry, rules: rules);
    expect(result.byPlayer['A1']!.points, 20 + 10);
  });

  test('captain scores 2x and vice-captain scores 1.5x', () {
    const score = LiveScore(
      matchId: 'match_mens_1',
      team1: 'Team A',
      team2: 'Team B',
      status: 'live',
      innings: [
        Innings(
          number: 1,
          battingTeam: 'Team A',
          bowlingTeam: 'Team B',
          openingStriker: 'A1',
          openingNonStriker: 'A2',
          openingBowler: 'B1',
          batters: [
            BatterInnings(name: 'A1', runs: 10, balls: 8),
            BatterInnings(name: 'A2', runs: 8, balls: 6),
          ],
        ),
      ],
    );
    final entry = FantasyEntry(
      userId: 'u1',
      userName: 'A',
      matchId: 'match_mens_1',
      players: [
        _player('A1', 'Team A'),
        _player('A2', 'Team A'),
        _player('A3', 'Team A'),
        _player('A4', 'Team A'),
        _player('B1', 'Team B'),
        _player('B2', 'Team B'),
        _player('B3', 'Team B'),
        _player('B4', 'Team B'),
      ],
      captain: 'A1',
      viceCaptain: 'A2',
    );

    final result = FantasyEngine.score(score, entry);
    expect(result.byPlayer['A1']!.points, (10 + 4) * 2);
    expect(result.byPlayer['A2']!.points, 8 * 1.5);
    expect(result.total, (10 + 4) * 2 + 8 * 1.5);
  });

  test('fantasy pool drops placeholder Player 1-7 names', () {
    expect(FantasyEngine.isPlaceholderName('Player 1'), isTrue);
    expect(FantasyEngine.isPlaceholderName('Player 7'), isTrue);
    expect(FantasyEngine.isPlaceholderName('Vedant Chaudhari'), isFalse);
  });

  test('CricHeroes run-out text still awards fielding points', () {
    const score = LiveScore(
      matchId: 'match_boys_1',
      team1: 'Team A',
      team2: 'Team B',
      status: 'completed',
      innings: [
        Innings(
          number: 1,
          battingTeam: 'Team B',
          bowlingTeam: 'Team A',
          openingStriker: 'B1',
          openingNonStriker: 'B2',
          openingBowler: 'A1',
          batters: [
            BatterInnings(
              name: 'B1',
              runs: 4,
              balls: 3,
              out: true,
              dismissal: 'run out A3',
            ),
          ],
        ),
      ],
    );
    final entry = FantasyEntry(
      userId: 'u1',
      userName: 'A',
      matchId: 'match_boys_1',
      players: [
        _player('A1', 'Team A'),
        _player('A2', 'Team A'),
        _player('A3', 'Team A'),
        _player('A4', 'Team A'),
        _player('B1', 'Team B'),
        _player('B2', 'Team B'),
        _player('B3', 'Team B'),
        _player('B4', 'Team B'),
      ],
      captain: 'A3',
      viceCaptain: 'A1',
    );
    final result = FantasyEngine.score(score, entry);
    expect(result.byPlayer['A3']!.points, 12 * 2);
  });
}
