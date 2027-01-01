import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/fantasy.dart';
import '../../../models/fantasy_scoring_rules.dart';
import '../../../models/live_score.dart';
import '../../../models/team.dart';
import '../../../models/tournament.dart';
import '../../../providers/auction_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/auction_service.dart';
import '../../../services/fantasy_engine.dart';
import '../../../services/fantasy_scoring_service.dart';
import '../../../services/fantasy_service.dart';
import '../../../services/live_scorecard_feed.dart';
import '../../../services/predictor_engine.dart';
import '../../../services/team_roster_service.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/jcpl_team_names.dart';
import '../../../utils/match_teams.dart';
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
  List<Team> _categoryTeams = [];
  bool _loading = true;
  bool _saving = false;
  bool _editing = true;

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
    final category = widget.match.category ?? 'mens';
    final categoryTeams = await AuctionService().getCategoryTeams(category);
    final uid = auth.user?.uid ?? '';
    final saved = await _fantasy.watchEntry(widget.match.id, uid).first;
    if (!mounted) return;
    final score = widget.score;
    final pool = _poolFor(score, [
      ...categoryTeams,
      ...auction.teams,
    ]);
    setState(() {
      _categoryTeams = categoryTeams;
      _pool = pool;
      _draft = saved ??
          FantasyEntry(
            userId: uid,
            userName: auth.sessionDisplayName,
            matchId: widget.match.id,
          );
      _editing = saved == null || saved.players.length < FantasyEngine.squadSize;
      _loading = false;
    });
  }

  (String, String) get _fixtureTeams {
    final parts = splitMatchTeams(widget.match.name);
    return (
      parts.isNotEmpty ? parts.first : widget.score.team1,
      parts.length > 1 ? parts[1] : widget.score.team2,
    );
  }

  List<FantasyPlayer> _poolFor(LiveScore score, List<Team> auctionTeams) {
    final teams = _fixtureTeams;
    final scoreMatchesFixture =
        (JcplTeamNames.same(score.team1, teams.$1) &&
            JcplTeamNames.same(score.team2, teams.$2)) ||
        (JcplTeamNames.same(score.team1, teams.$2) &&
            JcplTeamNames.same(score.team2, teams.$1));
    return FantasyEngine.poolFor(
      team1: teams.$1,
      team2: teams.$2,
      roster: _roster,
      auctionTeams: auctionTeams,
      category: widget.match.category,
      team1Squad: scoreMatchesFixture
          ? FantasyEngine.namesOnScorecard(
              score,
              JcplTeamNames.same(score.team1, teams.$1)
                  ? score.team1
                  : score.team2,
            )
          : const [],
      team2Squad: scoreMatchesFixture
          ? FantasyEngine.namesOnScorecard(
              score,
              JcplTeamNames.same(score.team2, teams.$2)
                  ? score.team2
                  : score.team1,
            )
          : const [],
    );
  }

  void _remove(FantasyPlayer player) {
    final draft = _draft;
    if (draft == null || !_editing) return;
    final players = List<FantasyPlayer>.from(draft.players)
      ..removeWhere((p) => FantasyEngine.samePlayer(p.name, player.name));
    var captain = draft.captain;
    var viceCaptain = draft.viceCaptain;
    if (FantasyEngine.samePlayer(captain, player.name)) captain = '';
    if (FantasyEngine.samePlayer(viceCaptain, player.name)) viceCaptain = '';
    setState(() {
      _draft = draft.copyWith(
        players: players,
        captain: captain,
        viceCaptain: viceCaptain,
      );
    });
  }

  void _add(FantasyPlayer player) {
    final draft = _draft;
    if (draft == null || !_editing) return;
    if (draft.players
        .any((p) => FantasyEngine.samePlayer(p.name, player.name))) {
      return;
    }
    if (draft.players.length >= FantasyEngine.squadSize) return;
    final fromTeam =
        draft.players.where((p) => p.team == player.team).length;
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
    setState(() {
      _draft = draft.copyWith(players: [...draft.players, player]);
    });
  }

  Future<void> _openPicker(List<FantasyPlayer> pool) async {
    if (!_editing) return;
    final teams = _fixtureTeams;
    final picked = await showDialog<FantasyPlayer>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: _FantasyPlayerPicker(
          team1: teams.$1,
          team2: teams.$2,
          pool: pool,
          draft: _draft!,
        ),
      ),
    );
    if (picked != null) _add(picked);
  }

  void _setCaptain(FantasyPlayer player) {
    final draft = _draft;
    if (draft == null) return;
    if (!draft.players
        .any((p) => FantasyEngine.samePlayer(p.name, player.name))) {
      return;
    }
    var viceCaptain = draft.viceCaptain;
    if (FantasyEngine.samePlayer(viceCaptain, player.name)) {
      viceCaptain = '';
    }
    setState(() {
      _draft = draft.copyWith(captain: player.name, viceCaptain: viceCaptain);
    });
  }

  void _setViceCaptain(FantasyPlayer player) {
    final draft = _draft;
    if (draft == null) return;
    if (!draft.players
        .any((p) => FantasyEngine.samePlayer(p.name, player.name))) {
      return;
    }
    var captain = draft.captain;
    if (FantasyEngine.samePlayer(captain, player.name)) {
      captain = '';
    }
    setState(() {
      _draft = draft.copyWith(captain: captain, viceCaptain: player.name);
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
      setState(() {
        _draft = draft.copyWith(submittedAt: DateTime.now());
        _editing = false;
      });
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

  String _saveLabel(FantasyEntry draft) {
    if (draft.players.length != FantasyEngine.squadSize) {
      return 'Pick ${FantasyEngine.squadSize} players';
    }
    if (draft.captain.trim().isEmpty) return 'Pick a captain';
    if (draft.viceCaptain.trim().isEmpty) return 'Pick a vice-captain';
    return 'Save team';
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
            final pool = _loading
                ? _pool
                : _poolFor(score, [..._categoryTeams, ...auction.teams]);
            final teams = _fixtureTeams;
            return Scaffold(
              backgroundColor: AppTheme.backgroundColor,
              appBar: GameAppBar(
                title: '${teams.$1} vs ${teams.$2}',
                toolbarHeight: 72,
                titleWidget: _MatchTitle(team1: teams.$1, team2: teams.$2),
              ),
              body: _loading || _draft == null
                  ? const Center(child: CircularProgressIndicator())
                  : Column(
                      children: [
                        _Header(
                          score: score,
                          draft: _draft!,
                          locked: locked,
                          editing: _editing,
                          rules: rules,
                          team1: teams.$1,
                          team2: teams.$2,
                        ),
                        Expanded(
                          child: locked
                              ? _LockedView(
                                  score: score,
                                  draft: _draft!,
                                  fantasy: _fantasy,
                                  rules: rules,
                                )
                              : ListView(
                                  padding: const EdgeInsets.fromLTRB(
                                      16, 12, 16, 16),
                                  children: [
                                    _SquadBoard(
                                      draft: _draft!,
                                      score: score,
                                      rules: rules,
                                      locked: false,
                                      editing: _editing,
                                      onCaptain: _editing ? _setCaptain : null,
                                      onViceCaptain:
                                          _editing ? _setViceCaptain : null,
                                      onRemove: _editing ? _remove : null,
                                      onAdd: _editing
                                          ? () => _openPicker(pool)
                                          : null,
                                    ),
                                    if (pool.length < FantasyEngine.squadSize)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 12),
                                        child: Text(
                                          'Only ${pool.length} actual players listed for this match so far. Squads fill in from the auction and live scorecard.',
                                          style: TextStyle(
                                            color: Colors.grey[700],
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                        ),
                        if (!locked)
                          SafeArea(
                            child: Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 8, 16, 12),
                              child: SizedBox(
                                width: double.infinity,
                                child: _editing
                                    ? FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                          backgroundColor:
                                              AppTheme.primaryColor,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 14,
                                          ),
                                        ),
                                        onPressed: _saving
                                            ? null
                                            : () => _save(score),
                                        icon: _saving
                                            ? const SizedBox(
                                                width: 16,
                                                height: 16,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: Colors.white,
                                                ),
                                              )
                                            : const Icon(Icons.save),
                                        label: Text(_saveLabel(_draft!)),
                                      )
                                    : OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor:
                                              AppTheme.primaryColor,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 14,
                                          ),
                                        ),
                                        onPressed: () =>
                                            setState(() => _editing = true),
                                        icon: const Icon(Icons.edit),
                                        label: const Text('Edit team'),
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

class _MatchTitle extends StatelessWidget {
  final String team1;
  final String team2;

  const _MatchTitle({
    required this.team1,
    required this.team2,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            team1,
            maxLines: 1,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            'vs $team2',
            maxLines: 1,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  final LiveScore score;
  final FantasyEntry draft;
  final bool locked;
  final bool editing;
  final FantasyScoringRules rules;
  final String team1;
  final String team2;

  const _Header({
    required this.score,
    required this.draft,
    required this.locked,
    required this.editing,
    required this.rules,
    required this.team1,
    required this.team2,
  });

  @override
  Widget build(BuildContext context) {
    final result = PredictorEngine.firstBallBowled(score)
        ? FantasyEngine.score(score, draft, rules: rules)
        : null;
    final team1Count =
        draft.players.where((player) => player.team == team1).length;
    final team2Count =
        draft.players.where((player) => player.team == team2).length;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1E40AF),
            Color(0xFF6D28D9),
            Color(0xFFDB2777),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            locked
                ? 'TEAM LOCKED'
                : editing
                    ? 'CREATE YOUR TEAM'
                    : 'TEAM SUBMITTED',
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              letterSpacing: 1.2,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '$team1 vs $team2',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (PredictorEngine.firstBallBowled(score)) ...[
            const SizedBox(height: 6),
            Text(
              '${score.team1} ${score.team1Runs}/${score.team1Wickets} (${score.team1Overs})  •  ${score.team2} ${score.team2Runs}/${score.team2Wickets} (${score.team2Overs})',
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              _stat('${draft.players.length}/${FantasyEngine.squadSize}',
                  'Players'),
              _stat('$team1Count-$team2Count', 'Team split'),
              _stat(
                result == null
                    ? '-'
                    : result.total.toStringAsFixed(
                        result.total % 1 == 0 ? 0 : 1,
                      ),
                'Points',
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            locked
                ? 'Captain ${rules.captainMultiplier}x • Vice-captain ${rules.viceCaptainMultiplier}x • Live from the scorecard'
                : 'Max 4 from one team • Captain ${rules.captainMultiplier}x • Vice-captain ${rules.viceCaptainMultiplier}x • Edit until first ball',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 11,
            ),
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
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(label,
              style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      ),
    );
  }
}

class _SquadBoard extends StatelessWidget {
  final FantasyEntry draft;
  final LiveScore score;
  final FantasyScoringRules rules;
  final bool locked;
  final bool editing;
  final ValueChanged<FantasyPlayer>? onCaptain;
  final ValueChanged<FantasyPlayer>? onViceCaptain;
  final ValueChanged<FantasyPlayer>? onRemove;
  final VoidCallback? onAdd;
  final Map<String, double>? storedPoints;

  const _SquadBoard({
    required this.draft,
    required this.score,
    required this.rules,
    required this.locked,
    this.editing = false,
    this.onCaptain,
    this.onViceCaptain,
    this.onRemove,
    this.onAdd,
    this.storedPoints,
  });

  @override
  Widget build(BuildContext context) {
    final live = PredictorEngine.firstBallBowled(score)
        ? FantasyEngine.score(score, draft, rules: rules)
        : null;
    final slots = [
      ...draft.players,
      ...List<FantasyPlayer?>.filled(
        (FantasyEngine.squadSize - draft.players.length).clamp(0, 8),
        null,
      ),
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        gradient: AppTheme.stadiumGradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppTheme.midnight.withValues(alpha: 0.16),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'YOUR 8',
            style: TextStyle(
              color: Colors.white70,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            locked
                ? 'Final squad and points'
                : editing
                    ? 'Tap + to add a player from either team'
                    : 'Team submitted. Edit until the first ball.',
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < slots.length; i++)
            _SquadRow(
              index: i + 1,
              player: slots[i],
              draft: draft,
              points: slots[i] == null
                  ? null
                  : storedPoints?[slots[i]!.name] ??
                      live?.byPlayer[slots[i]!.name]?.points,
              breakdown: slots[i] == null
                  ? null
                  : live?.byPlayer[slots[i]!.name]?.breakdown,
              locked: locked,
              editing: editing,
              onCaptain: onCaptain,
              onViceCaptain: onViceCaptain,
              onRemove: onRemove,
              onAdd: onAdd,
            ),
        ],
      ),
    );
  }
}

class _SquadRow extends StatelessWidget {
  final int index;
  final FantasyPlayer? player;
  final FantasyEntry draft;
  final double? points;
  final List<String>? breakdown;
  final bool locked;
  final bool editing;
  final ValueChanged<FantasyPlayer>? onCaptain;
  final ValueChanged<FantasyPlayer>? onViceCaptain;
  final ValueChanged<FantasyPlayer>? onRemove;
  final VoidCallback? onAdd;

  const _SquadRow({
    required this.index,
    required this.player,
    required this.draft,
    required this.points,
    required this.breakdown,
    required this.locked,
    this.editing = false,
    this.onCaptain,
    this.onViceCaptain,
    this.onRemove,
    this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final selected = player;
    final isCaptain = selected != null &&
        FantasyEngine.samePlayer(selected.name, draft.captain);
    final isVice = selected != null &&
        FantasyEngine.samePlayer(selected.name, draft.viceCaptain);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: selected == null ? 0.08 : 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isCaptain
              ? const Color(0xFFFFD54F)
              : isVice
                  ? const Color(0xFF80D8FF)
                  : Colors.white24,
        ),
      ),
      child: selected == null
          ? Row(
              children: [
                Expanded(
                  child: Text(
                    'Player $index',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (editing)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: onAdd,
                    icon: const Icon(Icons.add_circle, color: Colors.white),
                    tooltip: 'Add player',
                  ),
              ],
            )
          : Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: Colors.white,
                  child: Text(
                    selected.name.isEmpty
                        ? '$index'
                        : selected.name[0].toUpperCase(),
                    style: const TextStyle(
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        selected.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        [
                          selected.team,
                          if (isCaptain) 'Captain',
                          if (isVice) 'Vice-captain',
                          if (breakdown != null && breakdown!.isNotEmpty)
                            breakdown!.take(2).join(' • '),
                        ].join(' • '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                if (points != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(
                      points!.toStringAsFixed(points! % 1 == 0 ? 0 : 1),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                if (editing) ...[
                  _RoleChip(
                    label: 'C',
                    selected: isCaptain,
                    onTap: onCaptain == null ? null : () => onCaptain!(selected),
                  ),
                  const SizedBox(width: 4),
                  _RoleChip(
                    label: 'VC',
                    selected: isVice,
                    onTap: onViceCaptain == null
                        ? null
                        : () => onViceCaptain!(selected),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed:
                        onRemove == null ? null : () => onRemove!(selected),
                    icon: const Icon(Icons.remove_circle, color: Colors.white),
                    tooltip: 'Remove player',
                  ),
                ] else if (isCaptain || isVice)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: isCaptain
                          ? const Color(0xFFFFD54F)
                          : const Color(0xFF80D8FF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      isCaptain ? 'C' : 'VC',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _RoleChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const _RoleChip({
    required this.label,
    required this.selected,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.white24,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppTheme.primaryColor : Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 11,
          ),
        ),
      ),
    );
  }
}

class _FantasyPlayerPicker extends StatefulWidget {
  final String team1;
  final String team2;
  final List<FantasyPlayer> pool;
  final FantasyEntry draft;

  const _FantasyPlayerPicker({
    required this.team1,
    required this.team2,
    required this.pool,
    required this.draft,
  });

  @override
  State<_FantasyPlayerPicker> createState() => _FantasyPlayerPickerState();
}

class _FantasyPlayerPickerState extends State<_FantasyPlayerPicker> {
  String? _teamFilter;

  @override
  Widget build(BuildContext context) {
    final available = widget.pool.where((player) {
      if (widget.draft.players
          .any((picked) => FantasyEngine.samePlayer(picked.name, player.name))) {
        return false;
      }
      if (_teamFilter != null && player.team != _teamFilter) return false;
      return true;
    }).toList();

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520, maxHeight: 640),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppTheme.stadiumGradient,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Select a player',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  ChoiceChip(
                    label: Text(widget.team1),
                    selected: _teamFilter == widget.team1,
                    selectedColor: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.16),
                    labelStyle: TextStyle(
                      color: _teamFilter == widget.team1
                          ? AppTheme.primaryColor
                          : Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                    onSelected: (_) => setState(() {
                      _teamFilter =
                          _teamFilter == widget.team1 ? null : widget.team1;
                    }),
                  ),
                  ChoiceChip(
                    label: Text(widget.team2),
                    selected: _teamFilter == widget.team2,
                    selectedColor: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.16),
                    labelStyle: TextStyle(
                      color: _teamFilter == widget.team2
                          ? AppTheme.primaryColor
                          : Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                    onSelected: (_) => setState(() {
                      _teamFilter =
                          _teamFilter == widget.team2 ? null : widget.team2;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: available.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'No more players available from this team.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: available.length,
                        itemBuilder: (context, index) {
                          final player = available[index];
                          return Card(
                            elevation: 0,
                            color: Colors.white.withValues(alpha: 0.94),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: AppTheme.primaryColor,
                                child: Text(
                                  player.name.isEmpty
                                      ? '?'
                                      : player.name[0].toUpperCase(),
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                              title: Text(
                                player.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(player.team),
                              trailing: const Icon(
                                Icons.add_circle,
                                color: AppTheme.primaryColor,
                              ),
                              onTap: () => Navigator.of(context).pop(player),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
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
                _SquadBoard(
                  draft: draft,
                  score: score,
                  rules: rules,
                  locked: true,
                  storedPoints:
                      useStored ? stored[draft.userId]?.byPlayer : null,
                ),
                const SizedBox(height: 8),
                Text(
                  'Your total  •  ${yourTotal.toStringAsFixed(yourTotal % 1 == 0 ? 0 : 1)} pts',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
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
                    return Card(
                      elevation: 0,
                      child: ListTile(
                        leading: CircleAvatar(child: Text('${row.key + 1}')),
                        title: Text(row.value.userName),
                        subtitle: Text(
                          [
                            if (row.value.captain.isNotEmpty)
                              'C: ${row.value.captain}',
                            if (row.value.viceCaptain.isNotEmpty)
                              'VC: ${row.value.viceCaptain}',
                          ].join(' • '),
                        ),
                        trailing: Text(
                          pts.toStringAsFixed(pts % 1 == 0 ? 0 : 1),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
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
