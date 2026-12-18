import 'package:cricket_predictor/models/live_score.dart';
import 'package:cricket_predictor/models/player_stats.dart';
import 'package:cricket_predictor/services/season_live_stats.dart';
import 'package:flutter_test/flutter_test.dart';

PlayerStats _player(String name, {int runs = 99}) {
  return PlayerStats(
    category: 'Mens',
    name: name,
    age: '',
    gender: 'Male',
    skill: 'Batsman',
    matchStatus: '',
    playerId: 1,
    cricheroesName: name,
    city: '',
    playingRole: '',
    battingHand: '',
    bowlingStyle: '',
    profileUrl: '',
    matches: 7,
    batting: BattingStats(
      innings: 7,
      notOut: 0,
      runs: runs,
      highScore: '40',
      avg: 10,
      sr: 100,
      thirties: 1,
      fifties: 0,
      hundreds: 0,
      fours: 4,
      sixes: 1,
      ducks: 0,
      won: 1,
      loss: 0,
    ),
    bowling: const BowlingStats(
      innings: 0,
      overs: '',
      maidens: 0,
      wickets: 3,
      runs: 20,
      best: '2/8',
      threeWickets: 0,
      fiveWickets: 0,
      economy: 5,
      sr: 12,
      avg: 6,
      wides: 0,
      noBalls: 0,
      dots: 0,
      fours: 0,
      sixes: 0,
    ),
    fielding: const FieldingStats(
      catches: 4,
      caughtBehind: 0,
      runOuts: 0,
      stumpings: 0,
      assistedRunOuts: 0,
    ),
  );
}

void main() {
  test('season stats ignore prior totals until a live score records them', () {
    final roster = [_player('Ketan Parikh')];
    final cleared = SeasonLiveStats.apply(roster, const []);
    expect(cleared.single.matches, 0);
    expect(cleared.single.batting.runs, 0);
    expect(cleared.single.bowling.wickets, 0);
    expect(cleared.single.fielding.catches, 0);

    final scored = SeasonLiveStats.apply(roster, [
      LiveScore(
        matchId: 'm1',
        team1: 'Team Prasad',
        team2: 'Team Amol',
        status: 'live',
        team1Squad: const ['Ketan Parikh'],
        innings: [
          Innings(
            number: 1,
            battingTeam: 'Team Prasad',
            bowlingTeam: 'Team Amol',
            openingStriker: 'Ketan Parikh',
            openingNonStriker: 'Other',
            openingBowler: 'Bowler',
            batters: const [
              BatterInnings(
                name: 'Ketan Parikh',
                runs: 36,
                balls: 20,
                fours: 3,
                sixes: 1,
              ),
            ],
            bowlers: const [
              BowlerSpell(name: 'Ketan Parikh', balls: 6, runs: 8, wickets: 1),
            ],
            events: const [
              BallEvent(
                kind: 'legal',
                runs: 0,
                bowler: 'Ketan Parikh',
                legalBall: true,
              ),
              BallEvent(
                kind: 'legal',
                runs: 0,
                wicket: 'caught',
                bowler: 'Other',
                fielder: 'Ketan Parikh',
                legalBall: true,
              ),
            ],
          ),
        ],
      ),
    ]);

    final player = scored.single;
    expect(player.matches, 1);
    expect(player.batting.runs, 36);
    expect(player.batting.highScore, '36*');
    expect(player.batting.notOut, 1);
    expect(player.bowling.wickets, 1);
    expect(player.bowling.overs, '1.0');
    expect(player.bowling.dots, 1);
    expect(player.fielding.catches, 1);
    expect(player.batting.runs, isNot(99));
  });

  test('january 2026 scorecards are not season 4', () {
    final roster = [_player('Ketan Parikh'), _player('Paras Bheda')];
    final scored = SeasonLiveStats.apply(roster, [
      LiveScore(
        matchId: 'match_2026_01_10_2',
        team1: 'Dalnex Dominator',
        team2: 'Fiery Sun Warriors',
        status: 'completed',
        dayName: 'Jan 10, 2026',
        team1Squad: const ['Ketan Parikh'],
        innings: const [
          Innings(
            number: 1,
            battingTeam: 'Dalnex Dominator',
            bowlingTeam: 'Fiery Sun Warriors',
            openingStriker: 'Ketan Parikh',
            openingNonStriker: 'Other',
            openingBowler: 'Bowler',
            batters: [
              BatterInnings(name: 'Ketan Parikh', runs: 15, balls: 10, out: true),
            ],
          ),
        ],
      ),
      LiveScore(
        matchId: 'match_2026_12_20_1',
        team1: 'Team Prasad',
        team2: 'Team Amol',
        status: 'completed',
        dayName: 'Dec 20, 2026',
        team1Squad: const ['Paras Bheda'],
        innings: const [
          Innings(
            number: 1,
            battingTeam: 'Team Prasad',
            bowlingTeam: 'Team Amol',
            openingStriker: 'Paras Bheda',
            openingNonStriker: 'Other',
            openingBowler: 'Bowler',
            batters: [
              BatterInnings(name: 'Paras Bheda', runs: 22, balls: 12, out: true),
            ],
          ),
        ],
      ),
    ]);

    final ketan = scored.firstWhere((p) => p.name == 'Ketan Parikh');
    final paras = scored.firstWhere((p) => p.name == 'Paras Bheda');
    expect(ketan.matches, 0);
    expect(ketan.batting.runs, 0);
    expect(paras.matches, 1);
    expect(paras.batting.runs, 22);
  });
}
