import 'package:cricket_predictor/models/team.dart';
import 'package:cricket_predictor/services/team_roster_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('roster finds players from published franchise names', () async {
    final roster = TeamRosterService();
    await roster.load();

    expect(roster.playersFor('AP 47'), contains('Amol Pawar'));
    expect(roster.playersFor('The Incredibles'), contains('Tanmay Shahane'));
    expect(roster.playersFor('Wicket Warriors'), contains('Gauri Kulkarni'));
    expect(roster.playersFor('Star Forge'), contains('Aarvi Behede'));
  });

  test('roster includes auction squads for the selected franchise', () async {
    final roster = TeamRosterService();
    await roster.load();

    final players = roster.playersFor(
      'AP 47',
      auctionTeams: [
        Team(
          id: 'team_1',
          name: 'AP 47',
          players: const ['Amol Pawar', 'Squad Player'],
        ),
      ],
    );
    expect(players, contains('Squad Player'));
  });

  test('roster hides Player 1-7 placeholders for the first boys match', () async {
    final roster = TeamRosterService();
    await roster.load();

    expect(roster.playersFor('Jade Syndicate', category: 'boys'), isEmpty);
    expect(
      roster.playersFor('Jade Syndicate', category: 'boys'),
      isNot(contains('Player 1')),
    );
    expect(
      roster.playersFor(
        'Jade Syndicate',
        category: 'boys',
        auctionTeams: [
          Team(
            id: 'team_4',
            name: 'Jade Syndicate',
            players: const ['Vedant Chaudhari', 'Squad Player'],
          ),
        ],
      ),
      containsAll(['Vedant Chaudhari', 'Squad Player']),
    );
  });
}
