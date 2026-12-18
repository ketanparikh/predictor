import 'dart:typed_data';

import 'package:excel/excel.dart' as excel;

class ScheduleTeam {
  final String code;
  final String name;
  final String category;
  final String group;

  const ScheduleTeam({
    required this.code,
    required this.name,
    required this.category,
    required this.group,
  });
}

class ScheduleFixture {
  final String id;
  final String category;
  final int matchNumber;
  final String team1;
  final String team2;
  final String date;
  final String time;
  final String venue;
  final String status;
  final String? stage;
  final int sortMinutes;

  const ScheduleFixture({
    required this.id,
    required this.category,
    required this.matchNumber,
    required this.team1,
    required this.team2,
    required this.date,
    required this.time,
    required this.venue,
    required this.status,
    required this.stage,
    required this.sortMinutes,
  });

  bool get isCeremony =>
      stage != null && stage!.toLowerCase().contains('ceremony');
}

class TournamentSchedule {
  final List<ScheduleTeam> teams;
  final List<ScheduleFixture> fixtures;

  const TournamentSchedule({
    required this.teams,
    required this.fixtures,
  });

  List<ScheduleFixture> fixturesFor(String category) {
    return fixtures.where((f) => f.category == category).toList();
  }
}

/// Reads `tournament_schedule_with_full_team_names.xlsx`.
///
/// Schedule sheets are a grid: a time column, then one or more dates,
/// each with Ground A / Ground B columns. The Team Names sheet is the
/// directory used to assign category, group, and canonical names.
class TournamentScheduleParser {
  static const assetPath =
      'assets/tournament_schedule_with_full_team_names.xlsx';

  static TournamentSchedule parse(Uint8List bytes) {
    final book = excel.Excel.decodeBytes(bytes);
    final sheets = book.tables.values.whereType<excel.Sheet>().toList();

    final teams = <ScheduleTeam>[];
    for (final sheet in sheets) {
      if (_isTeamDirectory(sheet)) {
        teams.addAll(_parseTeams(sheet));
      }
    }
    // The fixture grid was updated to AP 47 while the directory still says AK 47.
    for (var i = 0; i < teams.length; i++) {
      if (_TeamDirectory.keyOf(teams[i].name) == 'ak47') {
        teams[i] = ScheduleTeam(
          code: teams[i].code,
          name: 'AP 47',
          category: teams[i].category,
          group: teams[i].group,
        );
      }
    }

    final directory = _TeamDirectory(teams);
    final fixtures = <ScheduleFixture>[];
    for (final sheet in sheets) {
      if (_isTeamDirectory(sheet)) continue;
      fixtures.addAll(_parseScheduleSheet(sheet, directory));
    }

    fixtures.sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      if (byDate != 0) return byDate;
      final byTime = a.sortMinutes.compareTo(b.sortMinutes);
      if (byTime != 0) return byTime;
      return a.venue.compareTo(b.venue);
    });

    final counts = <String, int>{};
    final numbered = <ScheduleFixture>[];
    for (final fixture in fixtures) {
      final n = (counts[fixture.category] ?? 0) + 1;
      counts[fixture.category] = n;
      numbered.add(ScheduleFixture(
        id: 'match_${fixture.category}_$n',
        category: fixture.category,
        matchNumber: n,
        team1: fixture.team1,
        team2: fixture.team2,
        date: fixture.date,
        time: fixture.time,
        venue: fixture.venue,
        status: fixture.status,
        stage: fixture.stage,
        sortMinutes: fixture.sortMinutes,
      ));
    }

    return TournamentSchedule(teams: teams, fixtures: numbered);
  }

  static bool _isTeamDirectory(excel.Sheet sheet) {
    final limit = sheet.maxRows < 8 ? sheet.maxRows : 8;
    for (var i = 0; i < limit; i++) {
      final cells = _row(sheet, i).map((c) => c.toLowerCase());
      if (cells.any((c) => c.contains('team name'))) return true;
    }
    return false;
  }

  static List<ScheduleTeam> _parseTeams(excel.Sheet sheet) {
    var header = -1;
    var codeCol = 0;
    var nameCol = 1;
    var categoryCol = 2;
    var groupCol = 3;

    final limit = sheet.maxRows < 8 ? sheet.maxRows : 8;
    for (var i = 0; i < limit; i++) {
      final cells = _row(sheet, i);
      final lower = cells.map((c) => c.toLowerCase()).toList();
      if (!lower.any((c) => c.contains('team name'))) continue;
      header = i;
      codeCol = _indexWhere(lower, (c) => c.contains('code'), codeCol);
      nameCol = _indexWhere(lower, (c) => c.contains('team name'), nameCol);
      categoryCol =
          _indexWhere(lower, (c) => c.contains('category'), categoryCol);
      groupCol = _indexWhere(lower, (c) => c == 'group' || c.contains('group'),
          groupCol);
      break;
    }
    if (header < 0) return const [];

    final teams = <ScheduleTeam>[];
    for (var i = header + 1; i < sheet.maxRows; i++) {
      final row = _row(sheet, i);
      final name = _at(row, nameCol);
      if (name.isEmpty) continue;
      final category = _mapCategory(_at(row, categoryCol));
      if (category == null) continue;
      teams.add(ScheduleTeam(
        code: _at(row, codeCol),
        name: name,
        category: category,
        group: _at(row, groupCol).toUpperCase(),
      ));
    }
    return teams;
  }

  static List<ScheduleFixture> _parseScheduleSheet(
    excel.Sheet sheet,
    _TeamDirectory directory,
  ) {
    final rows = <List<String>>[];
    for (var i = 0; i < sheet.maxRows; i++) {
      rows.add(_row(sheet, i));
    }

    var headerIndex = -1;
    for (var i = 0; i < rows.length && i < 8; i++) {
      final hasTime = rows[i].any((c) => c.toLowerCase() == 'time');
      final hasDate = rows[i].any((c) => _parseNamedDate(c) != null);
      if (hasTime && hasDate) {
        headerIndex = i;
        break;
      }
    }
    if (headerIndex < 0 || headerIndex + 1 >= rows.length) return const [];

    final header = rows[headerIndex];
    final grounds = rows[headerIndex + 1];
    var width = header.length;
    if (grounds.length > width) width = grounds.length;
    for (final row in rows) {
      if (row.length > width) width = row.length;
    }

    final dates = List<DateTime?>.filled(width, null);
    DateTime? current;
    for (var c = 0; c < width; c++) {
      final parsed = _parseNamedDate(_at(header, c));
      if (parsed != null) current = parsed;
      dates[c] = current;
    }

    final fixtures = <ScheduleFixture>[];
    for (var r = headerIndex + 2; r < rows.length; r++) {
      final row = rows[r];
      final timeRaw = _at(row, 0);
      final minutes = _slotStartMinutes(timeRaw);
      final timeLabel = _formatSlot(timeRaw);
      for (var c = 1; c < width; c++) {
        final cell = _at(row, c);
        if (cell.isEmpty) continue;
        final date = dates[c];
        if (date == null) continue;
        final ground = _at(grounds, c);
        final built = _fixtureFromCell(
          cell: cell,
          date: date,
          timeLabel: timeLabel.isEmpty ? 'TBD' : timeLabel,
          sortMinutes: minutes,
          venue: ground.isEmpty ? 'Trooferz' : ground,
          directory: directory,
        );
        if (built != null) fixtures.add(built);
      }
    }
    return fixtures;
  }

  static ScheduleFixture? _fixtureFromCell({
    required String cell,
    required DateTime date,
    required String timeLabel,
    required int sortMinutes,
    required String venue,
    required _TeamDirectory directory,
  }) {
    final text = cell.trim();
    final lower = text.toLowerCase();
    if (lower.isEmpty || lower == 'time' || lower.startsWith('ground ')) {
      return null;
    }
    if (_parseNamedDate(text) != null) return null;

    final dateStr =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

    final vs = RegExp(r'^(.+?)\s+vs\.?\s+(.+)$', caseSensitive: false)
        .firstMatch(text);
    if (vs != null) {
      final left = directory.canonical(vs.group(1)!);
      final right = directory.canonical(vs.group(2)!);
      final category = directory.categoryFor(left, right) ??
          _mapCategory(text) ??
          'events';
      return ScheduleFixture(
        id: '',
        category: category,
        matchNumber: 0,
        team1: left,
        team2: right,
        date: dateStr,
        time: timeLabel,
        venue: venue,
        status: 'upcoming',
        stage: null,
        sortMinutes: sortMinutes,
      );
    }

    if (lower.contains('ceremony')) {
      return ScheduleFixture(
        id: '',
        category: 'events',
        matchNumber: 0,
        team1: text,
        team2: '',
        date: dateStr,
        time: timeLabel,
        venue: venue,
        status: 'upcoming',
        stage: text,
        sortMinutes: sortMinutes,
      );
    }

    final category = _mapCategory(text) ?? 'events';
    String stage = text;
    if (lower.contains('semi')) {
      final n = RegExp(r'(\d+)').firstMatch(text);
      stage = n != null ? 'Semi Final ${n.group(1)}' : 'Semi Final';
    } else if (lower.contains('final')) {
      stage = 'Final';
    }

    return ScheduleFixture(
      id: '',
      category: category,
      matchNumber: 0,
      team1: 'TBD',
      team2: 'TBD',
      date: dateStr,
      time: timeLabel,
      venue: venue,
      status: 'upcoming',
      stage: stage,
      sortMinutes: sortMinutes,
    );
  }

  static String? _mapCategory(String raw) {
    final v = raw.toLowerCase();
    if (v.contains('girl')) return 'girls';
    if (v.contains('boy')) return 'boys';
    if (v.contains('women')) return 'womens';
    if (v.contains('men')) return 'mens';
    return null;
  }

  static DateTime? _parseNamedDate(String text) {
    final match =
        RegExp(r'(\d{1,2})\s+([A-Za-z]{3,})\s+(\d{4})').firstMatch(text);
    if (match == null) return null;
    const months = {
      'jan': 1,
      'january': 1,
      'feb': 2,
      'february': 2,
      'mar': 3,
      'march': 3,
      'apr': 4,
      'april': 4,
      'may': 5,
      'jun': 6,
      'june': 6,
      'jul': 7,
      'july': 7,
      'aug': 8,
      'august': 8,
      'sep': 9,
      'sept': 9,
      'september': 9,
      'oct': 10,
      'october': 10,
      'nov': 11,
      'november': 11,
      'dec': 12,
      'december': 12,
    };
    final month = months[match.group(2)!.toLowerCase()];
    final day = int.tryParse(match.group(1)!);
    final year = int.tryParse(match.group(3)!);
    if (month == null || day == null || year == null) return null;
    return DateTime(year, month, day);
  }

  static int _slotStartMinutes(String raw) {
    final match =
        RegExp(r'(\d{1,2})\s*(AM|PM)', caseSensitive: false).firstMatch(raw);
    if (match == null) return 0;
    var hour = int.tryParse(match.group(1)!) ?? 0;
    final ap = match.group(2)!.toUpperCase();
    if (ap == 'PM' && hour != 12) hour += 12;
    if (ap == 'AM' && hour == 12) hour = 0;
    return hour * 60;
  }

  static String _formatSlot(String raw) {
    final match = RegExp(
      r'(\d{1,2})\s*(AM|PM)\s*-\s*(\d{1,2})\s*(AM|PM)',
      caseSensitive: false,
    ).firstMatch(raw.trim());
    if (match == null) return raw.trim();
    final startHour = int.parse(match.group(1)!);
    final startAp = match.group(2)!.toUpperCase();
    final endHour = int.parse(match.group(3)!);
    final endAp = match.group(4)!.toUpperCase();
    if (startAp == endAp) return '$startHour–$endHour $endAp';
    return '$startHour $startAp–$endHour $endAp';
  }

  static List<String> _row(excel.Sheet sheet, int index) {
    if (index < 0 || index >= sheet.rows.length) return const [];
    return sheet.rows[index].map(_cellText).toList();
  }

  static String _cellText(excel.Data? data) {
    final value = data?.value;
    if (value == null) return '';
    if (value is excel.TextCellValue) {
      final dynamic inner = value.value;
      if (inner is String) return _clean(inner);
      try {
        final dynamic plain = inner.toPlainText();
        if (plain is String) return _clean(plain);
      } catch (_) {}
    }
    return _clean(value.toString());
  }

  static String _clean(String value) {
    return value
        .replaceAll('\u00a0', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _at(List<String> row, int index) {
    if (index < 0 || index >= row.length) return '';
    return row[index];
  }

  static int _indexWhere(
    List<String> cells,
    bool Function(String) test,
    int fallback,
  ) {
    final index = cells.indexWhere(test);
    return index >= 0 ? index : fallback;
  }
}

class _TeamDirectory {
  final Map<String, ScheduleTeam> _byKey = {};

  _TeamDirectory(List<ScheduleTeam> teams) {
    for (final team in teams) {
      _byKey[_key(team.name)] = team;
    }
  }

  String canonical(String raw) {
    return find(raw)?.name ?? _cleanName(raw);
  }

  String? categoryFor(String left, String right) {
    return find(left)?.category ?? find(right)?.category;
  }

  static String keyOf(String raw) => _key(raw);

  ScheduleTeam? find(String raw) {
    final key = _aliases[_key(raw)] ?? _key(raw);
    if (key.isEmpty) return null;
    final direct = _byKey[key];
    if (direct != null) return direct;
    if (_byKey.containsKey('${key}s')) return _byKey['${key}s'];
    if (key.endsWith('s') && _byKey.containsKey(key.substring(0, key.length - 1))) {
      return _byKey[key.substring(0, key.length - 1)];
    }
    return null;
  }

  static const _aliases = {'ak47': 'ap47'};

  static String _cleanName(String raw) =>
      raw.replaceAll(RegExp(r'\s+'), ' ').trim();

  static String _key(String raw) =>
      raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');
}
