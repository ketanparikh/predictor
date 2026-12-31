import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/bracket.dart';
import 'tournament_schedule_parser.dart';

class BracketScheduleData {
  final Map<String, List<Map<String, dynamic>>> seed;
  final Map<String, List<BracketMatch>> matches;

  const BracketScheduleData({
    required this.seed,
    required this.matches,
  });
}

/// Teams and fixtures for the Bracket Challenge, taken from the JCPL 4 workbook.
Future<BracketScheduleData> loadBracketSchedule() async {
  final data = await rootBundle.load(TournamentScheduleParser.assetPath);
  return bracketScheduleFromParsed(
    TournamentScheduleParser.parse(data.buffer.asUint8List()),
  );
}

BracketScheduleData bracketScheduleFromParsed(TournamentSchedule schedule) {
  final seed = <String, List<Map<String, dynamic>>>{};
  for (final team in schedule.teams) {
    seed.putIfAbsent(team.category, () => []).add({
      'name': team.name,
      'group': team.group,
      'played': 0,
      'won': 0,
      'lost': 0,
      'nrr': 0.0,
      'points': 0,
    });
  }

  final matches = <String, List<BracketMatch>>{};
  for (final fixture in schedule.fixtures) {
    if (fixture.team2.trim().isEmpty) continue;
    if (fixture.category != 'mens' &&
        fixture.category != 'womens' &&
        fixture.category != 'boys' &&
        fixture.category != 'girls') {
      continue;
    }
    matches.putIfAbsent(fixture.category, () => []).add(
          BracketMatch(
            id: fixture.id,
            team1: fixture.team1,
            team2: fixture.team2,
            group: _groupFor(schedule.teams, fixture),
            date: _displayDate(fixture.date),
            time: fixture.time,
          ),
        );
  }

  return BracketScheduleData(seed: seed, matches: matches);
}

String _groupFor(List<ScheduleTeam> teams, ScheduleFixture fixture) {
  for (final team in teams) {
    if (team.name == fixture.team1 || team.name == fixture.team2) {
      return team.group.isEmpty ? 'all' : team.group;
    }
  }
  return 'all';
}

String _displayDate(String raw) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return raw;
  return DateFormat('MMM dd, yyyy').format(parsed);
}
