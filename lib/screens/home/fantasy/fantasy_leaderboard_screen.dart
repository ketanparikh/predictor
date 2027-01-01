import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/fantasy.dart';
import '../../../models/fantasy_scoring_rules.dart';
import '../../../models/live_score.dart';
import '../../../models/tournament.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/game_provider.dart';
import '../../../services/fantasy_engine.dart';
import '../../../services/fantasy_scoring_service.dart';
import '../../../services/fantasy_service.dart';
import '../../../services/live_scorecard_feed.dart';
import '../../../services/predictor_engine.dart';
import '../../../theme/app_theme.dart';

class FantasyLeaderboardScreen extends StatefulWidget {
  const FantasyLeaderboardScreen({super.key});

  @override
  State<FantasyLeaderboardScreen> createState() =>
      _FantasyLeaderboardScreenState();
}

class _FantasyLeaderboardScreenState extends State<FantasyLeaderboardScreen> {
  final _fantasy = FantasyService();
  final _scoring = FantasyScoringService();
  late final Stream<Map<String, LiveScore>> _scoreStream;
  late final Stream<FantasyScoringRules> _rulesStream;
  Map<String, List<FantasyEntry>> _entries = {};
  Map<String, List<FantasyMatchScore>> _stored = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _scoreStream = LiveScorecardFeed().watch();
    _rulesStream = _scoring.watchRules();
    _load();
  }

  Future<void> _load() async {
    final game = Provider.of<GameProvider>(context, listen: false);
    if (!game.tournamentsLoaded) await game.loadTournaments();
    final fixtures = [
      for (final day in game.tournaments) ...day.matches,
    ];
    final entries = <String, List<FantasyEntry>>{};
    final stored = <String, List<FantasyMatchScore>>{};
    for (final match in fixtures) {
      try {
        entries[match.id] = await _fantasy.fetchEntries(match.id);
        stored[match.id] = await _fantasy.fetchScores(match.id);
      } catch (_) {
        entries[match.id] = const [];
        stored[match.id] = const [];
      }
    }
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _stored = stored;
      _loading = false;
    });
  }

  List<_FantasyBoardRow> _rows({
    required List<MatchInfo> fixtures,
    required Map<String, LiveScore> scores,
    required FantasyScoringRules rules,
  }) {
    final linked = PredictorEngine.linkedScores(
      matches: fixtures,
      scores: scores,
    );
    final totals = <String, _FantasyBoardRow>{};
    for (final match in fixtures) {
      final score = linked[match.id] ?? scores[match.id];
      final stored = {
        for (final item in _stored[match.id] ?? const <FantasyMatchScore>[])
          item.userId: item,
      };
      for (final entry in _entries[match.id] ?? const <FantasyEntry>[]) {
        var points = 0.0;
        if (score != null && PredictorEngine.firstBallBowled(score)) {
          if (score.isComplete && stored[entry.userId] != null) {
            points = stored[entry.userId]!.total;
          } else {
            points = FantasyEngine.score(score, entry, rules: rules).total;
          }
        }
        final existing = totals[entry.userId];
        totals[entry.userId] = _FantasyBoardRow(
          userId: entry.userId,
          userName: entry.userName,
          total: (existing?.total ?? 0) + points,
          matches: (existing?.matches ?? 0) + 1,
        );
      }
    }
    final rows = totals.values.toList()
      ..sort((a, b) {
        final byPoints = b.total.compareTo(a.total);
        if (byPoints != 0) return byPoints;
        return a.userName.toLowerCase().compareTo(b.userName.toLowerCase());
      });
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final game = Provider.of<GameProvider>(context);
    final auth = Provider.of<AuthProvider>(context);
    final fixtures = [
      for (final day in game.tournaments) ...day.matches,
    ];

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFEDE9FE),
            Color(0xFFF5F3FF),
            Color(0xFFEEF2FF),
          ],
        ),
      ),
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : StreamBuilder<FantasyScoringRules>(
              stream: _rulesStream,
              builder: (context, rulesSnap) {
                final rules = rulesSnap.data ?? FantasyScoringRules.defaults;
                return StreamBuilder<Map<String, LiveScore>>(
                  stream: _scoreStream,
                  builder: (context, scoreSnap) {
                    final rows = _rows(
                      fixtures: fixtures,
                      scores: scoreSnap.data ?? {},
                      rules: rules,
                    );
                    if (rows.isEmpty) {
                      return const Center(
                        child: Text('No Fantasy teams submitted yet.'),
                      );
                    }
                    return ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      itemCount: rows.length + 1,
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          return const Padding(
                            padding: EdgeInsets.only(bottom: 12),
                            child: Text(
                              'Cumulative across all Fantasy matches',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                          );
                        }
                        final row = rows[index - 1];
                        final mine = row.userId == auth.user?.uid;
                        return Card(
                          elevation: 0,
                          color: mine
                              ? AppTheme.primaryColor.withValues(alpha: 0.08)
                              : Colors.white,
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: index <= 3
                                  ? AppTheme.primaryColor
                                  : Colors.grey.shade300,
                              child: Text(
                                '$index',
                                style: TextStyle(
                                  color: index <= 3
                                      ? Colors.white
                                      : Colors.black87,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            title: Text(
                              mine ? '${row.userName} (You)' : row.userName,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text('${row.matches} teams'),
                            trailing: Text(
                              row.total.toStringAsFixed(
                                row.total % 1 == 0 ? 0 : 1,
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
    );
  }
}

class _FantasyBoardRow {
  final String userId;
  final String userName;
  final double total;
  final int matches;

  const _FantasyBoardRow({
    required this.userId,
    required this.userName,
    required this.total,
    required this.matches,
  });
}
