import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/tournament.dart';
import 'tournament_schedule_parser.dart';

/// Builds predictor tournaments from the JCPL 4 workbook.
///
/// Each distinct date becomes a Tournament, and matches on that date
/// keep the JCPL 4 fixture ids such as `match_mens_1`.
class FixtureTournamentService {
  static const _excelPath = TournamentScheduleParser.assetPath;
  static const _questionFile = 'assets/config/prediction_bank.json';
  static const bool _debug = true;

  Future<List<Tournament>> loadTournamentsFromExcel() async {
    final data = await rootBundle.load(_excelPath);
    return tournamentsFromSchedule(
      TournamentScheduleParser.parse(data.buffer.asUint8List()),
    );
  }

  /// JCPL 4 fixtures that can be scored on the Live tab.
  static List<Tournament> tournamentsFromSchedule(TournamentSchedule schedule) {
    final matchesByDate = <String, List<MatchInfo>>{};
    for (final fixture in schedule.fixtures) {
      if (fixture.isCeremony) continue;
      if (fixture.team2.trim().isEmpty) continue;
      if (fixture.category != 'mens' &&
          fixture.category != 'womens' &&
          fixture.category != 'boys' &&
          fixture.category != 'girls') {
        continue;
      }
      matchesByDate.putIfAbsent(fixture.date, () => []).add(
            MatchInfo(
              id: fixture.id,
              name: '${fixture.team1} vs ${fixture.team2}',
              date: fixture.date,
              questionFile: _questionFile,
              time: fixture.time.trim().isEmpty ? null : fixture.time,
              category: fixture.category,
            ),
          );
    }

    final tournaments = <Tournament>[];
    final dateKeys = matchesByDate.keys.toList()..sort();
    for (final dateKey in dateKeys) {
      final matches = matchesByDate[dateKey] ?? [];
      if (matches.isEmpty) continue;
      var displayName = dateKey;
      try {
        displayName = DateFormat('MMM dd, yyyy').format(DateTime.parse(dateKey));
      } catch (_) {}
      tournaments.add(
        Tournament(
          id: dateKey,
          name: displayName,
          matches: matches,
        ),
      );
    }
    return tournaments;
  }

  /// Shared date parsing logic, exposed for testing.
  static String parseDateValueForTest(dynamic rawValue) =>
      _parseDateValue(rawValue);

  static String _parseDateValue(dynamic rawValue) {
    if (rawValue is DateTime) {
      try {
        return DateFormat('yyyy-MM-dd').format(rawValue);
      } catch (_) {}
    }

    final dateValue = _getCellValue(rawValue);

    try {
      if (dateValue is num && dateValue > 1) {
        final excelEpoch = DateTime(1899, 12, 30);
        final dt = excelEpoch.add(Duration(days: dateValue.toInt()));
        return DateFormat('yyyy-MM-dd').format(dt);
      }

      var s = dateValue?.toString().trim() ?? '';
      if (s.isEmpty) return 'TBD';

      s = _cleanDateString(s);
      if (_debug) {
        print('[FixtureTournamentService] cleaned date="$s"');
      }

      try {
        final dt = DateTime.parse(s);
        return DateFormat('yyyy-MM-dd').format(dt);
      } catch (_) {}

      const patterns = [
        'dd-MMM-yy',
        'd-MMM-yy',
        'dd-MMM-yyyy',
        'd-MMM-yyyy',
        'dd MMM yy',
        'd MMM yy',
        'dd MMM yyyy',
        'd MMM yyyy',
        'dd MMMM yyyy',
        'd MMMM yyyy',
        'dd-MM-yyyy',
        'd-MM-yyyy',
        'dd-M-yyyy',
        'd-M-yyyy',
        'dd.MM.yyyy',
        'd.MM.yyyy',
        'MM/dd/yyyy',
      ];
      for (final pattern in patterns) {
        try {
          final dt = DateFormat(pattern).parseStrict(s);
          return DateFormat('yyyy-MM-dd').format(dt);
        } catch (_) {}
      }

      final fallbackYear =
          DateTime.now().year >= 2026 ? 2026 : DateTime.now().year;
      final noYearMatch = RegExp(r'^(\d{1,2})\s+([A-Za-z]+)$').firstMatch(s);
      if (noYearMatch != null) {
        final day = noYearMatch.group(1)!;
        final mon = noYearMatch.group(2)!;
        final candidate = '$day $mon $fallbackYear';
        try {
          final dt = DateFormat('d MMMM yyyy').parseStrict(candidate);
          return DateFormat('yyyy-MM-dd').format(dt);
        } catch (_) {
          try {
            final dt = DateFormat('d MMM yyyy').parseStrict(candidate);
            return DateFormat('yyyy-MM-dd').format(dt);
          } catch (_) {}
        }
      }

      final parts = s.split(RegExp(r'[/-]'));
      if (parts.length == 3) {
        final d = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        final y = int.tryParse(parts[2]);
        if (d != null && m != null && y != null) {
          final dt = DateTime(y, m, d);
          return DateFormat('yyyy-MM-dd').format(dt);
        }
      }
    } catch (_) {}
    if (_debug) {
      print('[FixtureTournamentService] unable to parse date from "$rawValue"');
    }
    return 'TBD';
  }

  static dynamic _getCellValue(dynamic cellValue) {
    if (cellValue == null) return null;
    try {
      final str = cellValue.toString();
      final doubleValue = double.tryParse(str);
      if (doubleValue != null) return doubleValue;
      final intValue = int.tryParse(str);
      if (intValue != null) return intValue;
      return str;
    } catch (_) {
      return null;
    }
  }

  static String _cleanDateString(String s) {
    var cleaned = s.trim();
    cleaned = cleaned.replaceFirst(
        RegExp(
            r'^(mon(day)?|tue(sday)?|wed(nesday)?|thu(rsday)?|fri(day)?|sat(urday)?|sun(day)?)\s*[,.-]?\s+',
            caseSensitive: false),
        '');
    cleaned = cleaned.replaceAllMapped(
      RegExp(r'\b(\d+)(st|nd|rd|th)\b', caseSensitive: false),
      (match) => match.group(1) ?? '',
    );
    cleaned = cleaned.replaceAll(',', ' ');
    cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();
    return cleaned;
  }
}
