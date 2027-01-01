import 'dart:io';

import 'package:cricket_predictor/services/tournament_schedule_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses the JCPL 4 tournament schedule with full team names', () {
    final bytes = File('assets/tournament_schedule_with_full_team_names.xlsx')
        .readAsBytesSync();
    final schedule = TournamentScheduleParser.parse(bytes);

    expect(schedule.teams, hasLength(23));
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
    expect(schedule.teams.where((t) => t.category == 'girls'), hasLength(2));
    expect(schedule.teams.map((t) => t.name), containsAll([
      'AP 47',
      'HOY Blitzers',
      'TripHobo Tigers',
      'Global Mavericks',
      'Wynisco Strikers',
      'HOY Supernovas',
    ]));
    expect(schedule.teams.map((t) => t.name), isNot(contains('AK 47')));
    expect(schedule.teams.map((t) => t.name), isNot(contains('MIOnicks')));
    expect(schedule.teams.map((t) => t.name), isNot(contains('Team Paras')));

    expect(schedule.fixtures, hasLength(57));
    expect(
      schedule.fixtures.where((f) => f.category == 'mens'),
      hasLength(33),
    );
    expect(
      schedule.fixtures.where((f) => f.category == 'womens'),
      hasLength(10),
    );
    expect(
      schedule.fixtures.where((f) => f.category == 'boys'),
      hasLength(6),
    );
    final girls = schedule.fixtures.where((f) => f.category == 'girls').toList();
    expect(girls, hasLength(3));
    expect(
      girls.every(
        (f) => f.team1 == 'Wicket Warriors' && f.team2 == 'Star Forge',
      ),
      isTrue,
    );
    expect(girls.map((f) => '${f.date} ${f.time}'), [
      '2027-01-09 5–6 PM',
      '2027-01-15 7–8 PM',
      '2027-01-17 5–6 PM',
    ]);
    expect(
      schedule.fixtures.where((f) => f.category == 'events'),
      hasLength(5),
    );

    final opener = schedule.fixtures.firstWhere(
      (f) => f.team1 == 'The Incredibles' && f.team2 == 'AP 47',
    );
    expect(opener.date, '2027-01-09');
    expect(opener.time, '7–8 AM');
    expect(opener.venue, 'Ground A');
    expect(opener.category, 'mens');

    final second = schedule.fixtures.firstWhere(
      (f) =>
          f.team1 == 'LD Clinic Jade Jaguars' && f.team2 == 'Inergy Strikers',
    );
    expect(second.date, '2027-01-09');
    expect(second.time, '8–9 AM');
    expect(second.venue, 'Ground A');
    expect(second.category, 'mens');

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
    expect(fridayBoys.time, '8–9 PM');

    final renamed = schedule.fixtures.firstWhere(
      (f) => f.team1 == 'Swing Trading Bulls' && f.team2 == 'HOY Blitzers',
    );
    expect(renamed.date, '2027-01-09');
    expect(renamed.time, '9–10 AM');

    final semi = schedule.fixtures.firstWhere(
      (f) => f.stage == 'Semi Final 1',
    );
    expect(semi.category, 'mens');
    expect(semi.date, '2027-01-17');
    expect(semi.time, '9–10 AM');
    expect(semi.team1, 'Mens Semi Finals 1');

    final menFinal = schedule.fixtures.firstWhere(
      (f) => f.category == 'mens' && f.stage == 'Final',
    );
    expect(menFinal.date, '2027-01-17');
    expect(menFinal.time, '7–8 PM');
    expect(menFinal.team1, 'Men Finals');

    final ceremony = schedule.fixtures.firstWhere((f) => f.isCeremony);
    expect(ceremony.team1, 'Opening Ceremony');
    expect(ceremony.date, '2027-01-08');
    expect(ceremony.time, '6–7 PM');
    expect(ceremony.category, 'events');

    final senior = schedule.fixtures.firstWhere(
      (f) => f.team1 == 'Senior Citizen',
    );
    expect(senior.date, '2027-01-08');
    expect(senior.category, 'events');
  });
}
