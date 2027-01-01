import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/bracket.dart';
import '../../../models/live_score.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/bracket_engine.dart';
import '../../../services/bracket_seed.dart';
import '../../../services/bracket_service.dart';
import '../../../services/live_score_service.dart';
import '../../../services/points_table_calculator.dart';
import '../../../theme/app_theme.dart';

class BracketLeaderboardScreen extends StatefulWidget {
  const BracketLeaderboardScreen({super.key});

  @override
  State<BracketLeaderboardScreen> createState() =>
      _BracketLeaderboardScreenState();
}

class _BracketLeaderboardScreenState extends State<BracketLeaderboardScreen> {
  final _service = BracketService();
  final _scores = LiveScoreService();
  Map<String, List<Map<String, dynamic>>> _seed = {};
  Map<String, List<BracketMatch>> _matches = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    try {
      final schedule = await loadBracketSchedule();
      _seed = schedule.seed;
      _matches = schedule.matches;
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  List<_BoardRow> _rows({
    required Map<String, List<BracketPicks>> byCategory,
    required Map<String, LiveScore> scores,
  }) {
    final live = PointsTableCalculator.merge(
      seedByCategory: _seed,
      scores: scores.values,
      leagueFixtures: {
        for (final entry in _matches.entries)
          entry.key: bracketFixtureRefs(
            entry.value.where((match) {
              final seed = _seed[entry.key] ?? const [];
              final team1 = BracketEngine.canonicalName(seed, match.team1);
              final team2 = BracketEngine.canonicalName(seed, match.team2);
              if (team1 == null || team2 == null) return false;
              final layout = BracketLayout.forId(entry.key);
              if (!layout.grouped) return true;
              return BracketEngine.groupOf(seed, team1) ==
                  BracketEngine.groupOf(seed, team2);
            }).toList(),
          ),
      },
    );
    final totals = <String, _BoardRow>{};

    for (final layout in BracketLayout.categories) {
      final seed = _seed[layout.categoryId] ?? [];
      final matches = _matches[layout.categoryId] ?? const <BracketMatch>[];
      final officialRanks = BracketEngine.knockoutRanks(
        layout: layout,
        standings: live[layout.categoryId] ?? seed,
        matches: matches,
        scores: scores,
      );
      final officialWinners = BracketEngine.officialWinners(
        layout: layout,
        ranks: officialRanks,
        scores: scores.values,
        adminWinners: const {},
        matches: matches,
      );
      for (final picks in byCategory[layout.categoryId] ?? const <BracketPicks>[]) {
        final score = BracketEngine.scorePicks(
          layout: layout,
          picks: picks,
          officialRankMap: officialRanks,
          officialWinnerMap: officialWinners,
          matches: matches,
          scores: scores,
        );
        final existing = totals[picks.userId];
        if (existing == null) {
          totals[picks.userId] = _BoardRow(
            userId: picks.userId,
            name: picks.userName,
            score: score,
          );
        } else {
          totals[picks.userId] = _BoardRow(
            userId: picks.userId,
            name: picks.userName.isNotEmpty ? picks.userName : existing.name,
            score: existing.score + score,
          );
        }
      }
    }

    final rows = totals.values.toList()
      ..sort((a, b) => b.score.points.compareTo(a.score.points));
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = Provider.of<AuthProvider>(context);
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return StreamBuilder<Map<String, LiveScore>>(
      stream: _scores.watchScores(),
      builder: (context, scoreSnap) {
        final scores = scoreSnap.data ?? {};
        return StreamBuilder<Map<String, List<BracketPicks>>>(
          stream: _service.watchAllPicks(),
          builder: (context, picksSnap) {
            final rows = _rows(
              byCategory: picksSnap.data ?? const {},
              scores: scores,
            );
            if (rows.isEmpty) {
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  const _BoardHeader(),
                  const SizedBox(height: 28),
                  Icon(Icons.emoji_events_outlined,
                      size: 48, color: Colors.amber.shade700),
                  const SizedBox(height: 12),
                  Text(
                    'No bracket picks yet.\nPlay a category to appear here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey[600], height: 1.4),
                  ),
                ],
              );
            }
            final podium = rows.take(3).toList();
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                const _BoardHeader(),
                const SizedBox(height: 16),
                _Podium(rows: podium, currentUserId: auth.user?.uid),
                const SizedBox(height: 18),
                Text(
                  'Full standings',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < rows.length; i++)
                  _StandingTile(
                    rank: i + 1,
                    row: rows[i],
                    mine: rows[i].userId == auth.user?.uid,
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class _BoardRow {
  final String userId;
  final String name;
  final BracketScore score;

  const _BoardRow({
    required this.userId,
    required this.name,
    required this.score,
  });
}

class _BoardHeader extends StatelessWidget {
  const _BoardHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        gradient: AppTheme.stadiumGradient,
        borderRadius: BorderRadius.circular(22),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'LIVE TOTALS',
            style: TextStyle(
              color: Colors.white70,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              fontSize: 12,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Every category counts',
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Correct +10  •  Wrong −5\nMen’s, Women’s, Boys and Girls update as soon as a Live tab match finishes.',
            style: TextStyle(color: Colors.white70, height: 1.35),
          ),
        ],
      ),
    );
  }
}

class _Podium extends StatelessWidget {
  final List<_BoardRow> rows;
  final String? currentUserId;

  const _Podium({required this.rows, required this.currentUserId});

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    final order = rows.length == 1
        ? [0]
        : rows.length == 2
            ? [1, 0]
            : [1, 0, 2];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final index in order) ...[
          if (index != order.first) const SizedBox(width: 8),
          Expanded(
            child: _PodiumCard(
              rank: index + 1,
              row: rows[index],
              mine: rows[index].userId == currentUserId,
              tall: index == 0,
            ),
          ),
        ],
      ],
    );
  }
}

class _PodiumCard extends StatelessWidget {
  final int rank;
  final _BoardRow row;
  final bool mine;
  final bool tall;

  const _PodiumCard({
    required this.rank,
    required this.row,
    required this.mine,
    required this.tall,
  });

  @override
  Widget build(BuildContext context) {
    final colors = switch (rank) {
      1 => const [Color(0xFFF59E0B), Color(0xFFB45309)],
      2 => const [Color(0xFF94A3B8), Color(0xFF475569)],
      _ => const [Color(0xFFD97706), Color(0xFF92400E)],
    };
    final sign = row.score.points > 0 ? '+' : '';
    return Container(
      padding: EdgeInsets.fromLTRB(10, tall ? 18 : 12, 10, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(18),
        border: mine ? Border.all(color: Colors.white, width: 2) : null,
      ),
      child: Column(
        children: [
          Text(
            rank == 1 ? '1st' : rank == 2 ? '2nd' : '3rd',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            row.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$sign${row.score.points}',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 20,
            ),
          ),
        ],
      ),
    );
  }
}

class _StandingTile extends StatelessWidget {
  final int rank;
  final _BoardRow row;
  final bool mine;

  const _StandingTile({
    required this.rank,
    required this.row,
    required this.mine,
  });

  @override
  Widget build(BuildContext context) {
    final sign = row.score.points > 0 ? '+' : '';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: mine ? const Color(0xFFEEF2FF) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: mine ? AppTheme.primaryColor : Colors.grey.shade200,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor:
                mine ? AppTheme.primaryColor : Colors.indigo.shade50,
            foregroundColor: mine ? Colors.white : AppTheme.midnight,
            child: Text(
              '$rank',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  mine ? '${row.name}  •  You' : row.name,
                  style: TextStyle(
                    fontWeight: mine ? FontWeight.w800 : FontWeight.w700,
                  ),
                ),
                Text(
                  '${row.score.correct} correct  •  ${row.score.wrong} wrong',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12),
                ),
              ],
            ),
          ),
          Text(
            '$sign${row.score.points}',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: row.score.points < 0
                  ? Colors.red.shade700
                  : AppTheme.primaryColor,
            ),
          ),
        ],
      ),
    );
  }
}
