import 'dart:convert';

import '../models/team.dart';
import 'jcpl_team_names.dart';

enum AuctionRosterAudience { boys, girls }

/// Maps cricket-auction-app Firestore auction JSON onto
/// Flutter [Team] rows used by the Teams tab (`team_1` … `team_12`).
class AuctionLiveMapper {
  static const placeholderTeams = 12;

  static List<Team> fromFirestoreData(
    Map<String, dynamic>? data, {
    AuctionRosterAudience? audience,
  }) {
    if (data == null) return const [];
    final raw = data['json'];
    if (raw is String && raw.trim().isNotEmpty) {
      return fromStateJson(raw, audience: audience);
    }
    if (raw is Map) {
      return fromState(Map<String, dynamic>.from(raw), audience: audience);
    }
    return const [];
  }

  static List<Team> fromStateJson(
    String json, {
    AuctionRosterAudience? audience,
  }) {
    try {
      final decoded = jsonDecode(json);
      if (decoded is! Map) return const [];
      return fromState(Map<String, dynamic>.from(decoded), audience: audience);
    } catch (_) {
      return const [];
    }
  }

  static List<Team> fromState(
    Map<String, dynamic> state, {
    AuctionRosterAudience? audience,
  }) {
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
        final player = playerById[id];
        if (player != null && !_matchesAudience(player, audience)) continue;
        addName(player?['name']?.toString());
      }
      for (final player in playerById.values) {
        if (!_matchesAudience(player, audience)) continue;
        final teamId = '${player['teamId'] ?? ''}'.trim();
        final status = '${player['status'] ?? ''}'.trim().toLowerCase();
        if (teamId.isEmpty || teamId != auctionId) continue;
        if (status == 'unsold' || status == 'upcoming' || status == 'in_auction') {
          continue;
        }
        addName(player['name']?.toString());
      }

      final captainPlayer = _playerNamed(playerById, captain);
      final vicePlayer = _playerNamed(playerById, viceCaptain);
      final shownCaptain = audience == null
          ? (captainPlayer == null || _matchesAudience(captainPlayer, audience)
              ? captain
              : null)
          : (captainPlayer != null &&
                  _matchesAudience(captainPlayer, audience) &&
                  _allottedToTeam(captainPlayer, auctionId)
              ? captain
              : null);
      final shownVice = audience == null
          ? (vicePlayer == null || _matchesAudience(vicePlayer, audience)
              ? viceCaptain
              : null)
          : (vicePlayer != null &&
                  _matchesAudience(vicePlayer, audience) &&
                  _allottedToTeam(vicePlayer, auctionId)
              ? viceCaptain
              : null);

      final ordered = _orderedSquad(
        names: names,
        captain: shownCaptain,
        viceCaptain: shownVice,
      );
      if (audience != null && ordered.isEmpty) continue;

      teams.add(Team(
        id: flutterId,
        name: JcplTeamNames.display(_cleanName(team['name']) ?? 'Team ${i + 1}'),
        players: ordered,
        captain: shownCaptain,
        viceCaptain: shownVice,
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

  /// True when this category has players actually allotted in the auction,
  /// not just franchise names copied from another category.
  static bool hasAllottedPlayers(
    Map<String, dynamic>? data, {
    AuctionRosterAudience? audience,
  }) {
    final state = _decodeState(data);
    if (state == null) return false;
    for (final item in (state['players'] as List? ?? const [])) {
      if (item is! Map) continue;
      final player = Map<String, dynamic>.from(item);
      if (!_matchesAudience(player, audience)) continue;
      final teamId = '${player['teamId'] ?? ''}'.trim();
      if (teamId.isEmpty || teamId == 'null') continue;
      final status = '${player['status'] ?? ''}'.trim().toLowerCase();
      final isLeader = player['isCaptain'] == true || player['isViceCaptain'] == true;
      if (status == 'sold' || isLeader) return true;
    }
    return false;
  }

  static Map<String, dynamic>? _decodeState(Map<String, dynamic>? data) {
    if (data == null) return null;
    final raw = data['json'];
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is! String || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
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

  static Map<String, dynamic>? _playerNamed(
    Map<String, Map<String, dynamic>> playerById,
    String? name,
  ) {
    if (name == null) return null;
    final needle = name.toLowerCase();
    for (final player in playerById.values) {
      if ('${player['name'] ?? ''}'.trim().toLowerCase() == needle) return player;
    }
    return null;
  }

  static bool _allottedToTeam(Map<String, dynamic> player, String auctionId) {
    final teamId = '${player['teamId'] ?? ''}'.trim();
    if (teamId.isEmpty || teamId != auctionId) return false;
    final status = '${player['status'] ?? ''}'.trim().toLowerCase();
    final isLeader = player['isCaptain'] == true || player['isViceCaptain'] == true;
    if (status == 'unsold' || status == 'upcoming' || status == 'in_auction') {
      return isLeader;
    }
    return status == 'sold' || isLeader;
  }

  static bool _matchesAudience(
    Map<String, dynamic> player,
    AuctionRosterAudience? audience,
  ) {
    if (audience == null) return true;
    final gender = '${player['gender'] ?? ''}'.trim().toLowerCase();
    if (gender.isEmpty) return true;
    final male = gender.startsWith('m') || gender == 'boy' || gender == 'boys';
    final female = gender.startsWith('f') ||
        gender == 'girl' ||
        gender == 'girls' ||
        gender == 'woman' ||
        gender == 'women';
    if (audience == AuctionRosterAudience.boys) return male;
    return female;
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
    return _capitalizeName(name);
  }

  static String _capitalizeName(String name) {
    return name.replaceAllMapped(
      RegExp(r'(^|[^A-Za-z0-9])([a-z])'),
      (match) => '${match[1]}${match[2]!.toUpperCase()}',
    );
  }
}
