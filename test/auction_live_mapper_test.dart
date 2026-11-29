import 'package:flutter_test/flutter_test.dart';
import 'package:cricket_predictor/utils/auction_live_mapper.dart';

void main() {
  test('maps sold squad members onto Flutter team ids as they are added', () {
    const json = '''
{
  "teams": [
    {
      "id": "team-1",
      "name": "Team Amol",
      "owner": "Amol",
      "captain": "Amol Captain",
      "viceCaptain": "Amol VC",
      "squad": ["p1", "p2", "p3"]
    },
    {
      "id": "team-2",
      "name": "Team Bharat",
      "captain": "Bharat",
      "squad": ["p4"]
    }
  ],
  "players": [
    {"id": "p1", "name": "Amol Captain", "status": "sold", "teamId": "team-1"},
    {"id": "p2", "name": "Amol VC", "status": "sold", "teamId": "team-1"},
    {"id": "p3", "name": "Rohit Sharma", "status": "sold", "teamId": "team-1"},
    {"id": "p4", "name": "Bharat", "status": "sold", "teamId": "team-2"},
    {"id": "p5", "name": "Upcoming Player", "status": "upcoming", "teamId": null}
  ]
}
''';

    final teams = AuctionLiveMapper.fromStateJson(json);
    expect(teams.map((t) => t.id), ['team_1', 'team_2']);

    final amol = teams.firstWhere((t) => t.id == 'team_1');
    expect(amol.name, 'Team Amol');
    expect(amol.captain, 'Amol Captain');
    expect(amol.viceCaptain, 'Amol VC');
    expect(amol.sponsor, 'Amol');
    expect(amol.players, ['Amol Captain', 'Amol VC', 'Rohit Sharma']);

    final bharat = teams.firstWhere((t) => t.id == 'team_2');
    expect(bharat.players, ['Bharat']);
  });

  test('includes a player sold onto a team even if squad list is stale', () {
    const json = '''
{
  "teams": [
    {"id": "team-1", "name": "Team Amol", "squad": ["p1"]}
  ],
  "players": [
    {"id": "p1", "name": "Captain", "status": "sold", "teamId": "team-1"},
    {"id": "p2", "name": "New Buy", "status": "sold", "teamId": "team-1"}
  ]
}
''';
    final teams = AuctionLiveMapper.fromStateJson(json);
    expect(teams.single.players, ['Captain', 'New Buy']);
  });
}
