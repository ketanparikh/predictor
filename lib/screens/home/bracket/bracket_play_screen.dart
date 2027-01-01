import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/bracket.dart';
import '../../../models/live_score.dart';
import '../../../providers/admin_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/bracket_engine.dart';
import '../../../services/bracket_seed.dart';
import '../../../services/bracket_service.dart';
import '../../../services/live_score_service.dart';
import '../../../services/points_table_calculator.dart';
import '../../../services/predictor_engine.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/match_teams.dart';

class BracketPlayScreen extends StatefulWidget {
  final String categoryId;
  const BracketPlayScreen({super.key, required this.categoryId});

  @override
  State<BracketPlayScreen> createState() => _BracketPlayScreenState();
}

class _BracketPlayScreenState extends State<BracketPlayScreen> {
  final _service = BracketService();
  final _scores = LiveScoreService();
  Map<String, List<Map<String, dynamic>>> _seed = {};
  Map<String, List<BracketMatch>> _matches = {};
  bool _loading = true;
  BracketPicks? _draft;
  bool _hydrated = false;
  bool _dirty = false;
  bool _saving = false;
  String? _hydratedUserId;
  String _view = 'all';

  BracketLayout get _layout => BracketLayout.forId(widget.categoryId);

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

  Future<void> _persist(BracketPicks picks) async {
    if (picks.userId.isEmpty) return;
    setState(() => _saving = true);
    try {
      await _service.savePicks(widget.categoryId, picks);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = Provider.of<AuthProvider>(context);
    final isAdmin = Provider.of<AdminProvider>(context).isAdmin;
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return StreamBuilder<Map<String, LiveScore>>(
      stream: _scores.watchScores(),
      builder: (context, scoreSnap) {
        final scores = scoreSnap.data ?? {};
        final seed = _seed[widget.categoryId] ?? [];
        final schedule = _matches[widget.categoryId] ?? const <BracketMatch>[];
        final league = schedule.where((match) {
          final team1 = BracketEngine.canonicalName(seed, match.team1);
          final team2 = BracketEngine.canonicalName(seed, match.team2);
          if (team1 == null || team2 == null) return false;
          if (!_layout.grouped) return true;
          return BracketEngine.groupOf(seed, team1) ==
              BracketEngine.groupOf(seed, team2);
        }).toList();
        final live = PointsTableCalculator.merge(
          seedByCategory: _seed,
          scores: scores.values,
          leagueFixtures: {
            for (final entry in _matches.entries)
              entry.key: bracketFixtureRefs(
                entry.value.where((match) {
                  final categorySeed = _seed[entry.key] ?? const [];
                  final team1 =
                      BracketEngine.canonicalName(categorySeed, match.team1);
                  final team2 =
                      BracketEngine.canonicalName(categorySeed, match.team2);
                  if (team1 == null || team2 == null) return false;
                  final layout = BracketLayout.forId(entry.key);
                  if (!layout.grouped) return true;
                  return BracketEngine.groupOf(categorySeed, team1) ==
                      BracketEngine.groupOf(categorySeed, team2);
                }).toList(),
              ),
          },
        );
        final officialStandings = live[widget.categoryId] ?? seed;

        return StreamBuilder<BracketConfig>(
          stream: _service.watchConfig(widget.categoryId),
          builder: (context, configSnap) {
            final config = configSnap.data ?? const BracketConfig();
            return StreamBuilder<List<BracketPicks>>(
              stream: _service.watchPicks(widget.categoryId),
              builder: (context, picksSnap) {
                final uid = auth.user?.uid ?? '';
                if (uid.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (picksSnap.connectionState == ConnectionState.waiting &&
                    picksSnap.data == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                final allPicks = picksSnap.data ?? [];
                BracketPicks? saved;
                for (final pick in allPicks) {
                  if (pick.userId == uid) saved = pick;
                }
                final restored = saved ??
                    BracketPicks(
                      userId: uid,
                      userName: auth.sessionDisplayName,
                    );
                if (!_hydrated || _hydratedUserId != uid) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted) return;
                    if (_hydrated && _hydratedUserId == uid) return;
                    setState(() {
                      _hydrated = true;
                      _dirty = false;
                      _hydratedUserId = uid;
                      _draft = restored;
                    });
                  });
                  return const Center(child: CircularProgressIndicator());
                }
                if (!_dirty &&
                    saved != null &&
                    (_draft == null ||
                        (_draft!.matchWinners.isEmpty &&
                            saved.matchWinners.isNotEmpty))) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted || _dirty || saved == null) return;
                    setState(() => _draft = saved);
                  });
                }
                final picks = _draft ??
                    BracketPicks(
                      userId: auth.user?.uid ?? '',
                      userName: auth.sessionDisplayName,
                    );
                final effectiveWinners = BracketEngine.effectiveMatchWinners(
                  matches: league,
                  picks: picks.matchWinners,
                  scores: scores,
                );
                final officialRanks = BracketEngine.knockoutRanks(
                  layout: _layout,
                  standings: officialStandings,
                  matches: schedule,
                  scores: scores,
                );
                final predictedRanks = BracketEngine.predictedKnockoutRanks(
                  layout: _layout,
                  seed: _seed[widget.categoryId] ?? const [],
                  matches: schedule,
                  matchWinners: picks.matchWinners,
                  scores: scores,
                );
                final officialReady =
                    officialRanks.values.any((rank) => rank.isNotEmpty);
                final displayRanks =
                    officialReady ? officialRanks : predictedRanks;
                final displayPicks = picks.copyWith(
                  matchWinners: {
                    ...picks.matchWinners,
                    ...effectiveWinners,
                  },
                  ranks: displayRanks,
                  winners: BracketEngine.pruneWinners(
                    picks.winners,
                    displayRanks,
                    _layout,
                  ),
                );
                final officialWinners = BracketEngine.officialWinners(
                  layout: _layout,
                  ranks: officialRanks,
                  scores: scores.values,
                  adminWinners: config.winners,
                  matches: schedule,
                );
                final myScore = BracketEngine.scorePicks(
                  layout: _layout,
                  picks: picks,
                  officialRankMap: officialRanks,
                  officialWinnerMap: officialWinners,
                  matches: schedule,
                  scores: scores,
                );

                Future<void> apply(BracketPicks next) async {
                  setState(() {
                    _dirty = true;
                    _draft = next;
                  });
                  await _persist(next);
                }

                String? lastDate;
                final pickedCount = schedule
                    .where((match) =>
                        (picks.matchWinners[match.id] ?? '').isNotEmpty)
                    .length;
                final visible = schedule.where((match) {
                  final official = BracketEngine.officialMatchWinner(
                    match,
                    scores,
                    matches: schedule,
                  );
                  final picked =
                      (picks.matchWinners[match.id] ?? '').isNotEmpty;
                  if (_view == 'open') return official == null && !picked;
                  if (_view == 'picked') return picked && official == null;
                  if (_view == 'done') return official != null;
                  return true;
                }).toList();
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    _ScoreBanner(
                      score: myScore,
                      locked: config.locked,
                      category: _layout.name,
                      picked: pickedCount,
                      total: schedule.length,
                    ),
                    if (_saving)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: LinearProgressIndicator(minHeight: 2),
                      ),
                    if (isAdmin)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Lock this category'),
                        value: config.locked,
                        onChanged: (value) =>
                            _service.setLocked(widget.categoryId, value),
                      ),
                    const SizedBox(height: 18),
                    Text(
                      'Match schedule',
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'Tap a team to pick the winner. You can change a pick until the first ball of that match. Correct +10, wrong −5.',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: Colors.grey[600]),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _ViewChip(
                          label: 'All',
                          selected: _view == 'all',
                          onTap: () => setState(() => _view = 'all'),
                        ),
                        _ViewChip(
                          label: 'To pick',
                          selected: _view == 'open',
                          onTap: () => setState(() => _view = 'open'),
                        ),
                        _ViewChip(
                          label: 'Picked',
                          selected: _view == 'picked',
                          onTap: () => setState(() => _view = 'picked'),
                        ),
                        _ViewChip(
                          label: 'Results',
                          selected: _view == 'done',
                          onTap: () => setState(() => _view = 'done'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (schedule.isEmpty)
                      Text(
                        'No scheduled matches found for this category yet.',
                        style: TextStyle(color: Colors.grey[600]),
                      )
                    else if (visible.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          'No matches in this view.',
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                      )
                    else
                      ...visible.map((match) {
                        final header = match.date != lastDate;
                        lastDate = match.date;
                        final official = BracketEngine.officialMatchWinner(
                          match,
                          scores,
                          matches: schedule,
                        );
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (header && match.date != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 14, bottom: 8),
                                child: _DateHeader(date: match.date!),
                              ),
                            _LeagueMatchTile(
                              match: match,
                              selected: picks.matchWinners[match.id],
                              official: official,
                              locked: config.locked ||
                                  official != null ||
                                  PredictorEngine.firstBallBowled(
                                    BracketEngine.scoreFor(
                                      match,
                                      scores,
                                      matches: schedule,
                                    ),
                                  ),
                              onPick: (team) {
                                apply(BracketEngine.setMatchWinner(
                                  picks: picks,
                                  layout: _layout,
                                  seed: seed,
                                  matches: league,
                                  scores: scores,
                                  matchId: match.id,
                                  team: team,
                                ));
                              },
                            ),
                          ],
                        );
                      }),
                    if (_layout.hasKnockout) ...[
                      const SizedBox(height: 24),
                      Text(
                        'Knockout',
                        style: theme.textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        _layout.hasSemis
                            ? 'Semi-finalists and finalists fill from your group match picks. A1 vs B2 and B1 vs A2.'
                            : 'The finalists fill from your league match picks. The top 2 teams play the final.',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: Colors.grey[600]),
                      ),
                      const SizedBox(height: 12),
                      _KnockoutBracket(
                        layout: _layout,
                        picks: displayPicks,
                        officialWinners: officialWinners,
                        locked: config.locked,
                        scores: scores,
                        schedule: schedule,
                        leagueIds: {for (final match in league) match.id},
                        onPick: (slot, team) {
                          apply(BracketEngine.setWinner(
                            picks.copyWith(
                              ranks: displayRanks,
                              winners: displayPicks.winners,
                            ),
                            _layout,
                            slot.id,
                            team,
                            ranks: displayRanks,
                          ));
                        },
                      ),
                    ],
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}

class _ScoreBanner extends StatelessWidget {
  final BracketScore score;
  final bool locked;
  final String category;
  final int picked;
  final int total;

  const _ScoreBanner({
    required this.score,
    required this.locked,
    required this.category,
    required this.picked,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final sign = score.points > 0 ? '+' : '';
    final progress = total == 0 ? 0.0 : picked / total;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        gradient: AppTheme.stadiumGradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppTheme.midnight.withValues(alpha: 0.18),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.account_tree, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      locked ? '$category  •  LOCKED' : category.toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                      ),
                    ),
                    Text(
                      '$sign${score.points} pts',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _StatPill(label: 'Correct', value: '${score.correct}', color: AppTheme.pitch),
              const SizedBox(width: 8),
              _StatPill(label: 'Wrong', value: '${score.wrong}', color: const Color(0xFFFF8A80)),
              const SizedBox(width: 8),
              _StatPill(label: 'Pending', value: '${score.pending}', color: const Color(0xFFFFD54F)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: Colors.white24,
                    color: AppTheme.pitch,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$picked / $total picked',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatPill({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _ViewChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ViewChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppTheme.primaryColor,
      labelStyle: TextStyle(
        fontWeight: FontWeight.w700,
        color: selected ? Colors.white : AppTheme.ink,
      ),
      showCheckmark: false,
    );
  }
}

class _DateHeader extends StatelessWidget {
  final String date;
  const _DateHeader({required this.date});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            color: AppTheme.cricketOrange,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          date,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
        const SizedBox(width: 10),
        const Expanded(child: Divider()),
      ],
    );
  }
}

class _LeagueMatchTile extends StatelessWidget {
  final BracketMatch match;
  final String? selected;
  final String? official;
  final bool locked;
  final ValueChanged<String> onPick;

  const _LeagueMatchTile({
    required this.match,
    required this.selected,
    required this.official,
    required this.locked,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final picked = (selected ?? '').isNotEmpty;
    final status = official != null
        ? (picked && sameTeam(selected!, official!)
            ? 'Correct  +10'
            : picked
                ? 'Missed  −5'
                : 'Result in')
        : picked
            ? 'Your pick is in'
            : locked
                ? 'Locked'
                : 'Tap a team';
    final statusColor = official != null
        ? (picked && sameTeam(selected!, official!)
            ? Colors.green.shade700
            : picked
                ? Colors.red.shade700
                : Colors.indigo.shade700)
        : picked
            ? AppTheme.cricketOrange
            : Colors.grey.shade600;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: official != null
              ? Colors.indigo.shade100
              : picked
                  ? AppTheme.cricketOrange.withValues(alpha: 0.45)
                  : Colors.grey.shade200,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.midnight.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              if (match.group.isNotEmpty && match.group != 'all')
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Group ${match.group}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ),
              const Spacer(),
              if (match.time != null)
                Text(
                  match.time!,
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _teamButton(match.team1)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppTheme.midnight,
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
              ),
              Expanded(child: _teamButton(match.team2)),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              status,
              style: TextStyle(
                color: statusColor,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _teamButton(String team) {
    final isSelected = selected != null && sameTeam(selected!, team);
    final won = official != null && sameTeam(official!, team);
    final wrong = official != null && isSelected && !won;
    final fill = won
        ? Colors.green.shade600
        : wrong
            ? Colors.red.shade600
            : isSelected
                ? AppTheme.cricketOrange
                : const Color(0xFFF4F1FF);
    final textColor = won || wrong || isSelected ? Colors.white : AppTheme.ink;
    return Material(
      color: fill,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: locked ? null : () => onPick(team),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Row(
            children: [
              Icon(
                won
                    ? Icons.emoji_events
                    : isSelected
                        ? Icons.check_circle
                        : Icons.circle_outlined,
                size: 16,
                color: textColor,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  team,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: textColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KnockoutBracket extends StatelessWidget {
  final BracketLayout layout;
  final BracketPicks picks;
  final Map<String, String> officialWinners;
  final bool locked;
  final Map<String, LiveScore> scores;
  final List<BracketMatch> schedule;
  final Set<String> leagueIds;
  final void Function(BracketSlot slot, String team) onPick;

  const _KnockoutBracket({
    required this.layout,
    required this.picks,
    required this.officialWinners,
    required this.locked,
    required this.scores,
    required this.schedule,
    required this.leagueIds,
    required this.onPick,
  });

  bool _slotLocked(BracketSlot slot) {
    if (locked || officialWinners[slot.id] != null) return true;
    final sides = BracketEngine.sidesFor(slot, picks.ranks, picks.winners);
    if (sides[0].isEmpty || sides[1].isEmpty) return false;
    final league = [
      for (final match in schedule)
        if (leagueIds.contains(match.id)) match,
    ];
    final leagueLiveIds = BracketEngine.assignedScores(league, scores)
        .values
        .map((score) => score.matchId)
        .toSet();
    for (final match in schedule) {
      if (leagueIds.contains(match.id)) continue;
      if (!matchHasTeams(match.team1, match.team2, sides[0], sides[1])) {
        continue;
      }
      if (PredictorEngine.firstBallBowled(
        BracketEngine.scoreFor(match, scores, matches: schedule),
      )) {
        return true;
      }
    }
    for (final score in scores.values) {
      if (leagueIds.contains(score.matchId) ||
          leagueLiveIds.contains(score.matchId)) {
        continue;
      }
      if (matchHasTeams(score.team1, score.team2, sides[0], sides[1]) &&
          PredictorEngine.firstBallBowled(score)) {
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final semis = layout.slots.where((s) => s.round == 'sf').toList();
    final finals = layout.slots.where((s) => s.round == 'final').toList();
    final finalists = finals.isEmpty
        ? const <String>[]
        : BracketEngine.sidesFor(finals.first, picks.ranks, picks.winners)
            .where((name) => name.isNotEmpty)
            .toList();

    final champion = finals.isEmpty ? null : picks.winners[finals.first.id];
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF120B3A), Color(0xFF1E1B4B)],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (champion != null && champion.isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFD54F).withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFFFD54F)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.emoji_events, color: Color(0xFFFFD54F)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Your champion: $champion',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else if (finalists.length == 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Finalists: ${finalists[0]}  vs  ${finalists[1]}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFFFD54F),
                ),
              ),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (semis.isNotEmpty)
                  SizedBox(
                    width: 230,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'SEMI-FINALS',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Colors.white70,
                            letterSpacing: 1,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final slot in semis) ...[
                          _BracketMatchCard(
                            slot: slot,
                            picks: picks,
                            official: officialWinners[slot.id],
                            locked: _slotLocked(slot),
                            onPick: onPick,
                          ),
                          const SizedBox(height: 16),
                        ],
                      ],
                    ),
                  ),
                if (semis.isNotEmpty && finals.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: CustomPaint(
                      size: const Size(28, 220),
                      painter: _BracketLinesPainter(count: semis.length),
                    ),
                  ),
                if (finals.isNotEmpty)
                  SizedBox(
                    width: 230,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'FINAL',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFFFD54F),
                            letterSpacing: 1,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (semis.length >= 2) const SizedBox(height: 48),
                        _BracketMatchCard(
                          slot: finals.first,
                          picks: picks,
                          official: officialWinners[finals.first.id],
                          locked: _slotLocked(finals.first),
                          onPick: onPick,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BracketLinesPainter extends CustomPainter {
  final int count;
  const _BracketLinesPainter({required this.count});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFFFD54F)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    if (count < 2) {
      canvas.drawLine(
        Offset(0, size.height / 2),
        Offset(size.width, size.height / 2),
        paint,
      );
      return;
    }
    final top = size.height * 0.25;
    final bottom = size.height * 0.75;
    final mid = size.height / 2;
    canvas.drawLine(Offset(0, top), Offset(size.width / 2, top), paint);
    canvas.drawLine(Offset(0, bottom), Offset(size.width / 2, bottom), paint);
    canvas.drawLine(
        Offset(size.width / 2, top), Offset(size.width / 2, bottom), paint);
    canvas.drawLine(
        Offset(size.width / 2, mid), Offset(size.width, mid), paint);
  }

  @override
  bool shouldRepaint(covariant _BracketLinesPainter oldDelegate) =>
      oldDelegate.count != count;
}

class _BracketMatchCard extends StatelessWidget {
  final BracketSlot slot;
  final BracketPicks picks;
  final String? official;
  final bool locked;
  final void Function(BracketSlot slot, String team) onPick;

  const _BracketMatchCard({
    required this.slot,
    required this.picks,
    required this.official,
    required this.locked,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final sides = BracketEngine.sidesFor(slot, picks.ranks, picks.winners);
    final pick = picks.winners[slot.id];
    return Container(
      width: 230,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x33FFD54F), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            slot.title.toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AppTheme.primaryColor,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 8),
          _seedButton(slot, sides[0], slot.homeKey, pick),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: Center(
              child: Text(
                'VS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.midnight,
                ),
              ),
            ),
          ),
          _seedButton(slot, sides[1], slot.awayKey, pick),
        ],
      ),
    );
  }

  Widget _seedButton(
    BracketSlot slot,
    String team,
    String seed,
    String? pick,
  ) {
    final hasTeam = team.isNotEmpty;
    final selected = hasTeam && pick != null && sameTeam(team, pick);
    final won = hasTeam && official != null && sameTeam(official!, team);
    final fill = won
        ? Colors.green.shade600
        : selected
            ? AppTheme.primaryColor
            : hasTeam
                ? const Color(0xFFEEF2FF)
                : Colors.grey.shade100;
    final textColor = won || selected ? Colors.white : (hasTeam ? AppTheme.ink : Colors.grey);
    return Material(
      color: fill,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: !hasTeam || locked ? null : () => onPick(slot, team),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: [
              Icon(
                won
                    ? Icons.emoji_events
                    : selected
                        ? Icons.check_circle
                        : Icons.circle_outlined,
                size: 16,
                color: textColor,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  hasTeam ? team : seed,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: textColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
