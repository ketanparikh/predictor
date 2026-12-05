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

  test('splits a kids roster into boys and girls by gender', () {
    const json = '''
{
  "teams": [
    {
      "id": "team-1",
      "name": "Team Kids",
      "captain": "Aryan",
      "viceCaptain": "Anaya",
      "squad": ["b1", "g1", "u1"]
    }
  ],
  "players": [
    {"id": "b1", "name": "Aryan", "status": "sold", "teamId": "team-1", "gender": "Male"},
    {"id": "g1", "name": "Anaya", "status": "sold", "teamId": "team-1", "gender": "Female"},
    {"id": "u1", "name": "Unlisted", "status": "sold", "teamId": "team-1"}
  ]
}
''';

    final boys = AuctionLiveMapper.fromStateJson(json, audience: AuctionRosterAudience.boys);
    expect(boys.single.players, ['Aryan', 'Unlisted']);
    expect(boys.single.captain, 'Aryan');
    expect(boys.single.viceCaptain, isNull);

    final girls = AuctionLiveMapper.fromStateJson(json, audience: AuctionRosterAudience.girls);
    expect(girls.single.players, ['Anaya', 'Unlisted']);
    expect(girls.single.captain, isNull);
    expect(girls.single.viceCaptain, 'Anaya');
  });

  test('allotted players ignore copied franchise names with nobody sold', () {
    const json = '''
{
  "teams": [
    {"id": "team-1", "name": "Team Amol", "owner": "Reliance Sports Ltd", "captain": "Amol pawar", "squad": []}
  ],
  "players": [
    {"id": "w1", "name": "Aarna Dubey", "status": "upcoming", "gender": "Female"}
  ]
}
''';
    final data = {'json': json};
    expect(AuctionLiveMapper.hasAllottedPlayers(data), isFalse);
    expect(
      AuctionLiveMapper.hasAllottedPlayers(data, audience: AuctionRosterAudience.girls),
      isFalse,
    );
  });

  test('boys count only male players allotted to a team', () {
    const json = '''
{
  "teams": [{"id": "team-9", "name": "Team Prasad", "squad": ["b1"]}],
  "players": [
    {"id": "b1", "name": "Hridhaan Parikh", "status": "sold", "teamId": "team-9", "gender": "Male"},
    {"id": "g1", "name": "Anaya", "status": "upcoming", "gender": "Female"}
  ]
}
''';
    final data = {'json': json};
    expect(
      AuctionLiveMapper.hasAllottedPlayers(data, audience: AuctionRosterAudience.boys),
      isTrue,
    );
    expect(
      AuctionLiveMapper.hasAllottedPlayers(data, audience: AuctionRosterAudience.girls),
      isFalse,
    );
  });

  test('boys list drops mens franchises that have no boy players', () {
    const json = '''
{
  "teams": [
    {
      "id": "team-1",
      "name": "Team Amol",
      "captain": "Amol pawar",
      "viceCaptain": "Pankaj",
      "squad": []
    },
    {
      "id": "team-9",
      "name": "Team Prasad",
      "captain": "Prasad Wagh",
      "squad": ["b1"]
    }
  ],
  "players": [
    {"id": "b1", "name": "Hridhaan Parikh", "status": "sold", "teamId": "team-9", "gender": "Male"}
  ]
}
''';
    final boys = AuctionLiveMapper.fromStateJson(
      json,
      audience: AuctionRosterAudience.boys,
    );
    expect(boys.map((t) => t.name), ['Team Prasad']);
    expect(boys.single.players, ['Hridhaan Parikh']);
    expect(boys.single.captain, isNull);
  });

  test('capitalizes team, captain, and player initials', () {
    const json = '''
{
  "teams": [
    {
      "id": "women-team-3",
      "name": "Team kanika",
      "captain": "kanika",
      "viceCaptain": "Pallavi Vichare",
      "squad": ["p1"]
    }
  ],
  "players": [
    {"id": "p1", "name": "kanika", "status": "sold", "teamId": "women-team-3"}
  ]
}
''';
    final team = AuctionLiveMapper.fromStateJson(json).single;
    expect(team.name, 'Team Kanika');
    expect(team.captain, 'Kanika');
    expect(team.viceCaptain, 'Pallavi Vichare');
    expect(team.players, ['Kanika', 'Pallavi Vichare']);
  });
}
