import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/fantasy.dart';
import '../../../models/fantasy_scoring_rules.dart';
import '../../../models/live_score.dart';
import '../../../models/tournament.dart';
import '../../../providers/admin_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/game_provider.dart';
import '../../../screens/admin/fantasy_scoring_admin_screen.dart';
import '../../../services/fantasy_engine.dart';
import '../../../services/fantasy_reconcile_service.dart';
import '../../../services/fantasy_scoring_service.dart';
import '../../../services/fantasy_service.dart';
import '../../../services/live_scorecard_feed.dart';
import '../../../services/predictor_engine.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/match_teams.dart';
import '../../../widgets/game_page.dart';
import 'fantasy_leaderboard_screen.dart';
import 'fantasy_rules_dialog.dart';
import 'fantasy_team_screen.dart';

class FantasyTab extends StatefulWidget {
  const FantasyTab({super.key});

  @override
  State<FantasyTab> createState() => _FantasyTabState();
}

class _FantasyTabState extends State<FantasyTab> {
  final _fantasy = FantasyService();
  final _scoring = FantasyScoringService();
  final _reconcile = FantasyReconcileService();
  late final Stream<Map<String, LiveScore>> _scoreStream;
  late final Stream<FantasyScoringRules> _rulesStream;
  String _filter = 'all';
  final _reconciledMatchIds = <String>{};

  @override
  void initState() {
    super.initState();
    _scoreStream = LiveScorecardFeed().watch();
    _rulesStream = _scoring.watchRules();
  }

  Future<void> _reconcileIfNeeded({
    required bool isAdmin,
    required List<MatchInfo> fixtures,
    required Map<String, LiveScore> scores,
    required FantasyScoringRules rules,
  }) async {
    if (!isAdmin) return;
    final linked = PredictorEngine.linkedScores(
      matches: fixtures,
      scores: scores,
    );
    for (final fixture in fixtures) {
      final score = linked[fixture.id] ?? scores[fixture.id];
      if (score == null || !score.isComplete) continue;
      if (!_reconciledMatchIds.add(fixture.id)) continue;
      try {
        await _fantasy.saveMatchMeta(
          matchId: fixture.id,
          team1: score.team1,
          team2: score.team2,
          date: fixture.date,
          time: fixture.time,
          liveMatchId: score.matchId,
        );
        await _reconcile.reconcileMatch(
          matchId: fixture.id,
          score: score,
          rules: rules,
        );
      } catch (_) {
        _reconciledMatchIds.remove(fixture.id);
      }
    }
  }

  List<_FantasyMatch> _matches(List<Tournament> tournaments) {
    final items = <_FantasyMatch>[];
    for (final day in tournaments) {
      for (final match in day.matches) {
        items.add(_FantasyMatch(day: day, match: match));
      }
    }
    return items;
  }

  LiveScore _scoreFor(
    _FantasyMatch item,
    Map<String, LiveScore> scores, {
    List<MatchInfo> matches = const [],
  }) {
    final linked = matches.isEmpty
        ? scores
        : PredictorEngine.linkedScores(matches: matches, scores: scores);
    final existing = linked[item.match.id] ?? scores[item.match.id];
    if (existing != null) return existing;
    final parts = splitMatchTeams(item.match.name);
    return LiveScore(
      matchId: item.match.id,
      team1: parts.isNotEmpty ? parts.first : item.match.name,
      team2: parts.length > 1 ? parts[1] : 'TBD',
      dayName: item.day.name,
      matchTime: item.match.time,
    );
  }

  @override
  Widget build(BuildContext context) {
    final game = Provider.of<GameProvider>(context);
    final auth = Provider.of<AuthProvider>(context);
    final isAdmin = Provider.of<AdminProvider>(context).isAdmin;

    if (!game.tournamentsLoaded) {
      return const Center(child: CircularProgressIndicator());
    }

    return StreamBuilder<FantasyScoringRules>(
      stream: _rulesStream,
      builder: (context, rulesSnap) {
        final rules = rulesSnap.data ?? FantasyScoringRules.defaults;
        return StreamBuilder<Map<String, LiveScore>>(
          stream: _scoreStream,
          builder: (context, snapshot) {
            final scores = snapshot.data ?? {};
            final fixtures = [
              for (final day in game.tournaments) ...day.matches,
            ];
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _reconcileIfNeeded(
                isAdmin: isAdmin,
                fixtures: fixtures,
                scores: scores,
                rules: rules,
              );
            });
            final matches = _matches(game.tournaments).where((item) {
              final score = _scoreFor(item, scores, matches: fixtures);
              if (_filter == 'all') return true;
              return score.status == _filter;
            }).toList()
              ..sort((a, b) {
                const order = {'live': 0, 'upcoming': 1, 'completed': 2};
                final as =
                    order[_scoreFor(a, scores, matches: fixtures).status] ?? 3;
                final bs =
                    order[_scoreFor(b, scores, matches: fixtures).status] ?? 3;
                if (as != bs) return as.compareTo(bs);
                return a.match.date.compareTo(b.match.date);
              });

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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                      decoration: BoxDecoration(
                        gradient: AppTheme.stadiumGradient,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.midnight.withValues(alpha: 0.18),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'FANTASY LEAGUE',
                            style: TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.4,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Pick 8 players and name your captain',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Max 4 from one team. Captain ${rules.captainMultiplier}x, vice-captain ${rules.viceCaptainMultiplier}x. Edit until the first ball.',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.8),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  backgroundColor:
                                      Colors.white.withValues(alpha: 0.16),
                                ),
                                onPressed: () {
                                  pushGamePage(
                                    context,
                                    title: 'Fantasy Leaderboard',
                                    body: const FantasyLeaderboardScreen(),
                                  );
                                },
                                icon: const Icon(Icons.emoji_events),
                                label: const Text('Leaderboard'),
                              ),
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  backgroundColor:
                                      Colors.white.withValues(alpha: 0.16),
                                ),
                                onPressed: () =>
                                    showFantasyRulesDialog(context, rules),
                                icon: const Icon(Icons.rule),
                                label: const Text('Rules'),
                              ),
                            ],
                          ),
                          if (isAdmin) ...[
                            const SizedBox(height: 8),
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        const FantasyScoringAdminScreen(),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.tune),
                              label: const Text('Change scoring points'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final filter in [
                            ('all', 'All', null),
                            ('upcoming', 'Open', Colors.orange),
                            ('live', 'Live', Colors.red),
                            ('completed', 'Completed', Colors.green),
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(filter.$2),
                                selected: _filter == filter.$1,
                                selectedColor:
                                    (filter.$3 ?? AppTheme.primaryColor)
                                        .withValues(alpha: 0.2),
                                onSelected: (_) =>
                                    setState(() => _filter = filter.$1),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: matches.isEmpty
                        ? Center(
                            child: Text(
                              'No matches to show',
                              style: TextStyle(color: Colors.grey[600]),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                            itemCount: matches.length,
                            itemBuilder: (context, index) {
                              final item = matches[index];
                              final score =
                                  _scoreFor(item, scores, matches: fixtures);
                              return _MatchCard(
                                item: item,
                                score: score,
                                rules: rules,
                                userId: auth.user?.uid,
                                fantasy: _fantasy,
                                onOpen: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => FantasyTeamScreen(
                                        match: item.match,
                                        dayName: item.day.name,
                                        score: score,
                                        fixtures: fixtures,
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _FantasyMatch {
  final Tournament day;
  final MatchInfo match;
  _FantasyMatch({required this.day, required this.match});
}

class _MatchCard extends StatelessWidget {
  final _FantasyMatch item;
  final LiveScore score;
  final FantasyScoringRules rules;
  final String? userId;
  final FantasyService fantasy;
  final VoidCallback onOpen;

  const _MatchCard({
    required this.item,
    required this.score,
    required this.rules,
    required this.userId,
    required this.fantasy,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    Color statusColor;
    switch (score.status) {
      case 'live':
        statusColor = Colors.red;
        break;
      case 'completed':
        statusColor = Colors.green;
        break;
      default:
        statusColor = Colors.orange;
    }

    Widget body({FantasyEntry? mine, double? points}) {
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: AppTheme.midnight.withValues(alpha: 0.08),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      item.day.name,
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    if (item.match.time != null)
                      Text(
                        item.match.time!,
                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                      ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        score.status.toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        score.team1,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'VS',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        score.team2,
                        textAlign: TextAlign.right,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  mine == null
                      ? (score.status == 'upcoming'
                          ? 'Pick 8 players, then captain and vice-captain'
                          : 'No team submitted')
                      : points == null
                          ? 'Team saved • ${mine.players.length}/8'
                          : '${points.toStringAsFixed(points % 1 == 0 ? 0 : 1)} pts • ${mine.players.length}/8',
                  style: TextStyle(color: Colors.grey[700]),
                ),
                if (mine != null &&
                    (mine.captain.isNotEmpty ||
                        mine.viceCaptain.isNotEmpty)) ...[
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (mine.captain.isNotEmpty) 'C: ${mine.captain}',
                      if (mine.viceCaptain.isNotEmpty)
                        'VC: ${mine.viceCaptain}',
                    ].join('  •  '),
                    style: const TextStyle(
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ],
                if (PredictorEngine.firstBallBowled(score)) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${score.team1} ${score.team1Runs}/${score.team1Wickets}  •  ${score.team2} ${score.team2Runs}/${score.team2Wickets}',
                    style: TextStyle(color: Colors.grey[600], fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    if (userId == null) return body();

    return StreamBuilder<FantasyEntry?>(
      stream: fantasy.watchEntry(item.match.id, userId!),
      builder: (context, snap) {
        final mine = snap.data;
        double? points;
        if (mine != null && PredictorEngine.firstBallBowled(score)) {
          points = FantasyEngine.score(score, mine, rules: rules).total;
        }
        if (mine == null || !score.isComplete) {
          return body(mine: mine, points: points);
        }
        return StreamBuilder<FantasyMatchScore?>(
          stream: fantasy.watchScore(item.match.id, userId!),
          builder: (context, scoreSnap) {
            return body(
              mine: mine,
              points: scoreSnap.data?.total ?? points,
            );
          },
        );
      },
    );
  }
}
