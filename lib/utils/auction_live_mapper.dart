import 'dart:convert';

import '../models/team.dart';

/// Maps cricket-auction-app Firestore `auctionLive/current` JSON onto
/// Flutter [Team] rows used by the Teams tab (`team_1` … `team_12`).
class AuctionLiveMapper {
  static const placeholderTeams = 12;

  static List<Team> fromFirestoreData(Map<String, dynamic>? data) {
    if (data == null) return const [];
    final raw = data['json'];
    if (raw is String && raw.trim().isNotEmpty) {
      return fromStateJson(raw);
    }
    if (raw is Map) {
      return fromState(Map<String, dynamic>.from(raw));
    }
    return const [];
  }

  static List<Team> fromStateJson(String json) {
    try {
      final decoded = jsonDecode(json);
      if (decoded is! Map) return const [];
      return fromState(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return const [];
    }
  }

  static List<Team> fromState(Map<String, dynamic> state) {
    final playerById = <String, Map<String, dynamic>>{};
    for (final item in (state['players'] as List? ?? const [])) {
      if (item is! Map) continue;
      final player = Map<String, dynamic>.from(item);
      final id = '${player['id'] ?? ''}'.trim();
      if (id.isNotEmpty) playerById[id] = player;
    }

    final teamsRaw = (state['teams'] as List? ?? const []);
    final teams = <Team>[];
    for (var i = 0; i < teamsRaw.length; i++) {
      final item = teamsRaw[i];
      if (item is! Map) continue;
      final team = Map<String, dynamic>.from(item);
      final auctionId = '${team['id'] ?? ''}'.trim();
      final flutterId = toFlutterTeamId(auctionId, i);
      final captain = _cleanName(team['captain']);
      final viceCaptain = _cleanName(team['viceCaptain']);
      final sponsor = _cleanName(team['owner']);
      final squadIds = (team['squad'] as List? ?? const [])
          .map((e) => '$e'.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      final names = <String>[];
      void addName(String? name) {
        final cleaned = _cleanName(name);
        if (cleaned == null) return;
        if (names.any((existing) => existing.toLowerCase() == cleaned.toLowerCase())) {
          return;
        }
        names.add(cleaned);
      }

      for (final id in squadIds) {
        addName(playerById[id]?['name']?.toString());
      }
      for (final player in playerById.values) {
        final teamId = '${player['teamId'] ?? ''}'.trim();
        final status = '${player['status'] ?? ''}'.trim().toLowerCase();
        if (teamId.isEmpty || teamId != auctionId) continue;
        if (status == 'unsold' || status == 'upcoming' || status == 'in_auction') {
          continue;
        }
        addName(player['name']?.toString());
      }

      final ordered = _orderedSquad(
        names: names,
        captain: captain,
        viceCaptain: viceCaptain,
      );

      teams.add(Team(
        id: flutterId,
        name: _cleanName(team['name']) ?? 'Team ${i + 1}',
        players: ordered,
        captain: captain,
        viceCaptain: viceCaptain,
        sponsor: sponsor,
      ));
    }

    teams.sort((a, b) {
      final aNum = int.tryParse(a.id.replaceAll('team_', '')) ?? 0;
      final bNum = int.tryParse(b.id.replaceAll('team_', '')) ?? 0;
      return aNum.compareTo(bNum);
    });
    return teams;
  }

  static String toFlutterTeamId(String auctionId, int index) {
    final match = RegExp(r'team[-_]?(\d+)', caseSensitive: false).firstMatch(auctionId);
    if (match != null) return 'team_${match.group(1)}';
    return 'team_${index + 1}';
  }

  static List<Team> placeholders() {
    return List.generate(
      placeholderTeams,
      (i) => Team(
        id: 'team_${i + 1}',
        name: 'Team ${i + 1}',
        players: const [],
      ),
    );
  }

  static List<String> _orderedSquad({
    required List<String> names,
    String? captain,
    String? viceCaptain,
  }) {
    String? match(String? needle) {
      if (needle == null) return null;
      for (final name in names) {
        if (name.toLowerCase() == needle.toLowerCase()) return name;
      }
      return needle;
    }

    final out = <String>[];
    void add(String? name) {
      if (name == null || name.trim().isEmpty) return;
      if (out.any((existing) => existing.toLowerCase() == name.toLowerCase())) {
        return;
      }
      out.add(name);
    }

    add(match(captain));
    add(match(viceCaptain));
    for (final name in names) {
      add(name);
    }
    return out;
  }

  static String? _cleanName(dynamic value) {
    if (value == null) return null;
    final name = '$value'.trim();
    if (name.isEmpty) return null;
    final lower = name.toLowerCase();
    if (lower == 'tba' ||
        lower.endsWith(' tba') ||
        lower.startsWith('tba ') ||
        lower == 'captain tba' ||
        lower == 'vice captain tba' ||
        lower == 'sponsor tba') {
      return null;
    }
    return name;
  }
}
