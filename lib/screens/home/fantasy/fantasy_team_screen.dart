import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/fantasy.dart';
import '../../../models/fantasy_scoring_rules.dart';
import '../../../models/live_score.dart';
import '../../../models/team.dart';
import '../../../models/tournament.dart';
import '../../../providers/auction_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/fantasy_engine.dart';
import '../../../services/fantasy_scoring_service.dart';
import '../../../services/fantasy_service.dart';
import '../../../services/live_scorecard_feed.dart';
import '../../../services/predictor_engine.dart';
import '../../../services/team_roster_service.dart';
import '../../../widgets/game_page.dart';

class FantasyTeamScreen extends StatefulWidget {
  final MatchInfo match;
  final String dayName;
  final LiveScore score;
  final List<MatchInfo> fixtures;

  const FantasyTeamScreen({
    super.key,
    required this.match,
    required this.dayName,
    required this.score,
    this.fixtures = const [],
  });

  @override
  State<FantasyTeamScreen> createState() => _FantasyTeamScreenState();
}

class _FantasyTeamScreenState extends State<FantasyTeamScreen> {
  final _fantasy = FantasyService();
  final _scoring = FantasyScoringService();
  final _roster = TeamRosterService();
  late final Stream<Map<String, LiveScore>> _scoreStream;
  late final Stream<FantasyScoringRules> _rulesStream;
  FantasyEntry? _draft;
  List<FantasyPlayer> _pool = [];
  bool _loading = true;
  bool _saving = false;
  String? _teamFilter;

  @override
  void initState() {
    super.initState();
    _scoreStream = LiveScorecardFeed().watch();
    _rulesStream = _scoring.watchRules();
    _boot();
  }

  Future<void> _boot() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final auction = Provider.of<AuctionProvider>(context, listen: false);
    await _roster.load();
    if (auction.teams.isEmpty) await auction.loadTeams();
    final uid = auth.user?.uid ?? '';
    final saved = await _fantasy.watchEntry(widget.match.id, uid).first;
    if (!mounted) return;
    final score = widget.score;
    final pool = _poolFor(score, auction.teams);
    setState(() {
      _pool = pool;
      _draft = saved ??
          FantasyEntry(
            userId: uid,
            userName: auth.sessionDisplayName,
            matchId: widget.match.id,
          );
      _loading = false;
    });
  }

  List<FantasyPlayer> _poolFor(LiveScore score, List<Team> auctionTeams) {
    return FantasyEngine.poolFor(
      team1: score.team1,
      team2: score.team2,
      roster: _roster,
      auctionTeams: auctionTeams,
      team1Squad: FantasyEngine.namesOnScorecard(score, score.team1),
      team2Squad: FantasyEngine.namesOnScorecard(score, score.team2),
    );
  }

  void _toggle(FantasyPlayer player) {
    final draft = _draft;
    if (draft == null) return;
    final exists =
        draft.players.any((p) => FantasyEngine.samePlayer(p.name, player.name));
    var players = List<FantasyPlayer>.from(draft.players);
    if (exists) {
      players.removeWhere((p) => FantasyEngine.samePlayer(p.name, player.name));
    } else {
      if (players.length >= FantasyEngine.squadSize) return;
      final fromTeam =
          players.where((p) => p.team == player.team).length;
      if (fromTeam >= FantasyEngine.maxFromTeam) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Maximum ${FantasyEngine.maxFromTeam} players from ${player.team}',
            ),
          ),
        );
        return;
      }
      players.add(player);
    }
    setState(() {
      _draft = draft.copyWith(players: players);
    });
  }

  Future<void> _save(LiveScore score) async {
    final draft = _draft;
    if (draft == null) return;
    final error = FantasyEngine.validate(draft);
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    setState(() => _saving = true);
    try {
      await _fantasy.saveEntry(
        draft,
        team1: score.team1,
        team2: score.team2,
        date: widget.match.date,
        time: widget.match.time,
        liveMatchId: score.matchId,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Fantasy team saved. You can edit until the first ball.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save team: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<FantasyScoringRules>(
      stream: _rulesStream,
      builder: (context, rulesSnap) {
        final rules = rulesSnap.data ?? FantasyScoringRules.defaults;
        return StreamBuilder<Map<String, LiveScore>>(
      stream: _scoreStream,
      builder: (context, snap) {
        final scores = snap.data ?? {};
        final fixtures =
            widget.fixtures.isEmpty ? [widget.match] : widget.fixtures;
        final linked = PredictorEngine.linkedScores(
          matches: fixtures,
          scores: scores,
        );
        final score = linked[widget.match.id] ??
            scores[widget.match.id] ??
            widget.score;
        final locked = PredictorEngine.firstBallBowled(score);
        final auction = Provider.of<AuctionProvider>(context);
        final pool = _loading ? _pool : _poolFor(score, auction.teams);
        return Scaffold(
          appBar: GameAppBar(
            title: '${score.team1} vs ${score.team2}',
          ),
          body: _loading || _draft == null
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    _Header(
                      score: score,
                      draft: _draft!,
                      locked: locked,
                      rules: rules,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          ChoiceChip(
                            label: Text(score.team1),
                            selected: _teamFilter == score.team1,
                            onSelected: (_) => setState(() {
                              _teamFilter =
                                  _teamFilter == score.team1 ? null : score.team1;
                            }),
                          ),
                          ChoiceChip(
                            label: Text(score.team2),
                            selected: _teamFilter == score.team2,
                            onSelected: (_) => setState(() {
                              _teamFilter =
                                  _teamFilter == score.team2 ? null : score.team2;
                            }),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: locked
                          ? _LockedView(
                              score: score,
                              draft: _draft!,
                              fantasy: _fantasy,
                              rules: rules,
                            )
                          : Column(
                              children: [
                                if (pool.length < FantasyEngine.squadSize)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        16, 8, 16, 0),
                                    child: Text(
                                      'Only ${pool.length} players listed for this match so far. Squads fill in from auction and the live scorecard.',
                                      style: TextStyle(color: Colors.grey[700]),
                                    ),
                                  ),
                                Expanded(
                                  child: _PlayerList(
                                    pool: pool.where((p) {
                                      if (_teamFilter != null &&
                                          p.team != _teamFilter) {
                                        return false;
                                      }
                                      return true;
                                    }).toList(),
                                    draft: _draft!,
                                    locked: locked,
                                    onToggle: _toggle,
                                  ),
                                ),
                              ],
                            ),
                    ),
                    if (!locked)
                      SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                          child: SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _saving ? null : () => _save(score),
                              icon: _saving
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.save),
                              label: Text(
                                _draft!.players.length == FantasyEngine.squadSize
                                    ? 'Save team'
                                    : 'Pick ${FantasyEngine.squadSize} players',
                              ),
                            ),
                          ),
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

class _Header extends StatelessWidget {
  final LiveScore score;
  final FantasyEntry draft;
  final bool locked;
  final FantasyScoringRules rules;

  const _Header({
    required this.score,
    required this.draft,
    required this.locked,
    required this.rules,
  });

  @override
  Widget build(BuildContext context) {
    final result = PredictorEngine.firstBallBowled(score)
        ? FantasyEngine.score(score, draft, rules: rules)
        : null;
    final team1Count =
        draft.players.where((player) => player.team == score.team1).length;
    final team2Count =
        draft.players.where((player) => player.team == score.team2).length;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      color: const Color(0xFF0F172A),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            locked ? 'TEAM LOCKED' : 'CREATE YOUR TEAM',
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              letterSpacing: 1,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (PredictorEngine.firstBallBowled(score)) ...[
            const SizedBox(height: 6),
            Text(
              '${score.team1} ${score.team1Runs}/${score.team1Wickets} (${score.team1Overs})  •  ${score.team2} ${score.team2Runs}/${score.team2Wickets} (${score.team2Overs})',
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              _stat('${draft.players.length}/${FantasyEngine.squadSize}', 'Players'),
              _stat('$team1Count-$team2Count', 'Team split'),
              _stat(
                result == null ? '-' : result.total.toStringAsFixed(0),
                'Points',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            locked
                ? 'Points update live from the Live scorecard'
                : '8 players from either side • Max 4 from one team • Edit until the first ball',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _stat(String value, String label) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      ),
    );
  }
}

class _PlayerList extends StatelessWidget {
  final List<FantasyPlayer> pool;
  final FantasyEntry draft;
  final bool locked;
  final ValueChanged<FantasyPlayer> onToggle;

  const _PlayerList({
    required this.pool,
    required this.draft,
    required this.locked,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    if (pool.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No squad listed for this match yet. Players appear after auction or when the scorecard squad is set.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      itemCount: pool.length,
      itemBuilder: (context, index) {
        final player = pool[index];
        final selected = draft.players
            .any((p) => FantasyEngine.samePlayer(p.name, player.name));
        return Card(
          color: selected ? Colors.orange.shade50 : null,
          child: ListTile(
            title: Text(
              player.name,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(player.team),
            trailing: IconButton(
              icon: Icon(
                selected ? Icons.remove_circle : Icons.add_circle,
                color: selected ? Colors.red : Colors.green,
              ),
              onPressed: locked ? null : () => onToggle(player),
            ),
          ),
        );
      },
    );
  }
}

class _LockedView extends StatelessWidget {
  final LiveScore score;
  final FantasyEntry draft;
  final FantasyService fantasy;
  final FantasyScoringRules rules;

  const _LockedView({
    required this.score,
    required this.draft,
    required this.fantasy,
    required this.rules,
  });

  @override
  Widget build(BuildContext context) {
    final liveResult = FantasyEngine.score(score, draft, rules: rules);
    return StreamBuilder<List<FantasyMatchScore>>(
      stream: fantasy.watchScores(draft.matchId),
      builder: (context, scoreSnap) {
        final stored = {
          for (final item in scoreSnap.data ?? const <FantasyMatchScore>[])
            item.userId: item,
        };
        final useStored = score.isComplete && stored.isNotEmpty;
        final yourTotal = useStored
            ? (stored[draft.userId]?.total ?? liveResult.total)
            : liveResult.total;
        return StreamBuilder<List<FantasyEntry>>(
          stream: fantasy.watchEntries(draft.matchId),
          builder: (context, snap) {
            final entries = [...(snap.data ?? [])];
            entries.sort((a, b) {
              final pa = useStored
                  ? (stored[a.userId]?.total ??
                      FantasyEngine.score(score, a, rules: rules).total)
                  : FantasyEngine.score(score, a, rules: rules).total;
              final pb = useStored
                  ? (stored[b.userId]?.total ??
                      FantasyEngine.score(score, b, rules: rules).total)
                  : FantasyEngine.score(score, b, rules: rules).total;
              return pb.compareTo(pa);
            });
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Your team  •  ${yourTotal.toStringAsFixed(0)} pts',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const SizedBox(height: 8),
                ...draft.players.map((player) {
                  final pts = liveResult.byPlayer[player.name];
                  final storedPts = stored[draft.userId]?.byPlayer[player.name];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(player.name),
                    subtitle: Text(pts?.breakdown.join(' • ') ?? player.team),
                    trailing: Text(
                      (useStored ? (storedPts ?? pts?.points ?? 0) : (pts?.points ?? 0))
                          .toStringAsFixed(0),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  );
                }),
                const SizedBox(height: 16),
                const Text(
                  'Match leaderboard',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const SizedBox(height: 8),
                if (entries.isEmpty)
                  const Text('No other teams yet.')
                else
                  ...entries.asMap().entries.map((row) {
                    final pts = useStored
                        ? (stored[row.value.userId]?.total ??
                            FantasyEngine.score(score, row.value, rules: rules)
                                .total)
                        : FantasyEngine.score(score, row.value, rules: rules)
                            .total;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(child: Text('${row.key + 1}')),
                      title: Text(row.value.userName),
                      trailing: Text(
                        pts.toStringAsFixed(0),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    );
                  }),
              ],
            );
          },
        );
      },
    );
  }
}
