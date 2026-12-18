import '../utils/jcpl_team_names.dart';

class Team {
  final String id;
  final String name;
  final List<String> players;
  final String? captain;
  final String? viceCaptain;
  final String? sponsor;

  Team({
    required this.id,
    required this.name,
    required this.players,
    this.captain,
    this.viceCaptain,
    this.sponsor,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'players': players,
      if (captain != null) 'captain': captain,
      if (viceCaptain != null) 'viceCaptain': viceCaptain,
      if (sponsor != null) 'sponsor': sponsor,
    };
  }

  factory Team.fromMap(Map<String, dynamic> map) {
    return Team(
      id: map['id'] as String,
      name: JcplTeamNames.display(map['name'] as String?),
      players: List<String>.from(map['players'] as List? ?? []),
      captain: map['captain'] as String?,
      viceCaptain: map['viceCaptain'] as String?,
      sponsor: map['sponsor'] as String?,
    );
  }

  Team copyWith({
    String? id,
    String? name,
    List<String>? players,
    String? captain,
    String? viceCaptain,
    String? sponsor,
  }) {
    return Team(
      id: id ?? this.id,
      name: name ?? this.name,
      players: players ?? this.players,
      captain: captain ?? this.captain,
      viceCaptain: viceCaptain ?? this.viceCaptain,
      sponsor: sponsor ?? this.sponsor,
    );
  }
}
