import 'dart:io';

import 'package:cricket_predictor/services/tournament_schedule_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses the JCPL 4 tournament schedule with full team names', () {
    final bytes = File('assets/tournament_schedule_with_full_team_names.xlsx')
        .readAsBytesSync();
    final schedule = TournamentScheduleParser.parse(bytes);

    expect(schedule.teams, hasLength(21));
    expect(
      schedule.teams.where((t) => t.category == 'mens' && t.group == 'A'),
      hasLength(6),
    );
    expect(
      schedule.teams.where((t) => t.category == 'mens' && t.group == 'B'),
      hasLength(6),
    );
    expect(schedule.teams.where((t) => t.category == 'womens'), hasLength(5));
    expect(schedule.teams.where((t) => t.category == 'boys'), hasLength(4));
    expect(schedule.teams.map((t) => t.name), isNot(contains('Team 1')));

    expect(schedule.teams.map((t) => t.name), contains('AP 47'));
    expect(schedule.teams.map((t) => t.name), isNot(contains('AK 47')));

    expect(schedule.fixtures, hasLength(56));
    expect(
      schedule.fixtures.where((f) => f.category == 'mens'),
      hasLength(33),
    );

    final opener = schedule.fixtures.firstWhere(
      (f) => f.team1 == 'The Incredibles' && f.team2 == 'AP 47',
    );
    expect(opener.date, '2027-01-09');
    expect(opener.time, '7–8 AM');
    expect(opener.venue, 'Ground A');
    expect(opener.category, 'mens');

    final added = schedule.fixtures.firstWhere(
      (f) => f.team1 == 'LD Clinic Jade Jaguars' && f.team2 == 'AP 47',
    );
    expect(added.date, '2027-01-09');
    expect(added.time, '10–11 PM');
    expect(added.venue, 'Ground A');
    expect(added.category, 'mens');

    final fridayBoys = schedule.fixtures.firstWhere(
      (f) => f.date == '2027-01-08' && f.category == 'boys',
    );
    expect(fridayBoys.team1, 'Jade Destroyers');
    expect(fridayBoys.team2, 'Jade Syndicate');

    final semi = schedule.fixtures.firstWhere(
      (f) => f.stage == 'Semi Final 1',
    );
    expect(semi.category, 'mens');
    expect(semi.date, '2027-01-17');
    expect(semi.team1, 'TBD');
    expect(semi.team2, 'TBD');

    final girlsFinal = schedule.fixtures.firstWhere(
      (f) => f.category == 'girls' && f.stage == 'Final',
    );
    expect(girlsFinal.date, '2027-01-17');

    final ceremony = schedule.fixtures.firstWhere((f) => f.isCeremony);
    expect(ceremony.team1, 'Opening Ceremony');
    expect(ceremony.date, '2027-01-08');
    expect(ceremony.category, 'events');
  });
}
