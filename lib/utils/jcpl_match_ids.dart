/// JCPL 3 fixtures used ids such as `match_2026_01_10_1`.
/// JCPL 4 fixtures use ids such as `match_mens_1`.
final _legacyJcpl3MatchId = RegExp(r'^match_\d{4}_\d{2}_\d{2}_\d+$');

bool isLegacyJcpl3MatchId(String? matchId) {
  final id = matchId?.trim() ?? '';
  return id.isNotEmpty && _legacyJcpl3MatchId.hasMatch(id);
}

Map<String, T> withoutLegacyJcpl3MatchIds<T>(Map<String, T> values) {
  return {
    for (final entry in values.entries)
      if (!isLegacyJcpl3MatchId(entry.key)) entry.key: entry.value,
  };
}
