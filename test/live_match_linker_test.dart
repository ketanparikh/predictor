import 'package:cricket_predictor/models/live_score.dart';
import 'package:cricket_predictor/services/live_match_linker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('CricHeroes clock times link to JCPL slot labels on the same date', () {
    const fixture = LiveFixtureRef(
      id: 'match_girls_2',
      team1: 'Wicket Warriors',
      team2: 'Star Forge',
      date: '2027-01-15',
      time: '7-8 AM',
    );
    const score = LiveScore(
      matchId: 'ch-99',
      team1: 'Wicket Warriors',
      team2: 'Star Forge',
      status: 'live',
      matchDate: '2027-01-15',
      matchTime: '7:30 AM',
      dayName: 'JCPL 4 Girls',
      team1Runs: 1,
    );

    final linked = linkLiveScores([fixture], {score.matchId: score});
    expect(linked['match_girls_2']?.matchId, 'ch-99');
  });

  test('repeated girls pairings stay on the matching date', () {
    const first = LiveFixtureRef(
      id: 'match_girls_1',
      team1: 'Wicket Warriors',
      team2: 'Star Forge',
      date: '2027-01-09',
      time: '7-8 AM',
    );
    const second = LiveFixtureRef(
      id: 'match_girls_2',
      team1: 'Wicket Warriors',
      team2: 'Star Forge',
      date: '2027-01-15',
      time: '7-8 AM',
    );
    const score = LiveScore(
      matchId: 'ch-100',
      team1: 'Wicket Warriors',
      team2: 'Star Forge',
      status: 'completed',
      matchDate: '2027-01-15',
      matchTime: '7:10 AM',
    );

    final linked = linkLiveScores([first, second], {score.matchId: score});
    expect(linked.containsKey('match_girls_1'), isFalse);
    expect(linked['match_girls_2']?.matchId, 'ch-100');
  });
}
