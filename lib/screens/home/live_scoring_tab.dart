import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/live_score.dart';
import '../../models/tournament.dart';
import '../../providers/admin_provider.dart';
import '../../providers/game_provider.dart';
import '../../services/cricheroes_live_service.dart';
import '../../services/live_match_linker.dart';
import '../../services/live_score_service.dart';
import '../../utils/jcpl_match_ids.dart';
import '../../utils/match_teams.dart';
import 'cricheroes_match_search.dart';
import 'scoreboard/match_scoreboard_screen.dart';

class LiveScoringTab extends StatefulWidget {
  const LiveScoringTab({super.key});

  @override
  State<LiveScoringTab> createState() => _LiveScoringTabState();
}

class _LiveScoringTabState extends State<LiveScoringTab> {
  final LiveScoreService _scoreService = LiveScoreService();
  final CricHeroesLiveService _cricheroes = CricHeroesLiveService();
  String _filter = 'all';
  CricHeroesLiveConfig _liveConfig = CricHeroesLiveConfig.empty;
  bool _configLoaded = false;
  StreamSubscription<CricHeroesLiveConfig>? _configSub;
  StreamSubscription<LiveScore>? _feedSub;
  int? _pollingMatchId;
  LiveScore? _localFeedScore;

  CricHeroesFeedMatch? get _testFeed =>
      _liveConfig.enabled && _liveConfig.matches.isNotEmpty
          ? _liveConfig.matches.first
          : null;

  @override
  void initState() {
    super.initState();
    _configSub = _cricheroes.watchConfig().listen((config) {
      if (!mounted) return;
      setState(() {
        _liveConfig = config;
        _configLoaded = true;
      });
      _syncFeedPoller();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final game = Provider.of<GameProvider>(context, listen: false);
      if (!game.tournamentsLoaded) {
        game.loadTournaments();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncFeedPoller();
  }

  @override
  void dispose() {
    _configSub?.cancel();
    _feedSub?.cancel();
    super.dispose();
  }

  void _syncFeedPoller() {
    final feed = _testFeed;
    if (feed == null) {
      _feedSub?.cancel();
      _feedSub = null;
      _pollingMatchId = null;
      _localFeedScore = null;
      return;
    }
    if (_pollingMatchId == feed.cricheroesMatchId && _feedSub != null) {
      return;
    }
    _feedSub?.cancel();
    _pollingMatchId = feed.cricheroesMatchId;
    _feedSub = _cricheroes
        .watchMatch(feed.cricheroesMatchId, interval: _liveConfig.pollInterval)
        .listen((score) {
      if (!mounted) return;
      setState(() => _localFeedScore = score);
    }, onError: (_) {});
  }

  List<_LiveMatch> _allMatches(
    List<Tournament> tournaments,
    Map<String, LiveScore> scores,
  ) {
    final matches = <_LiveMatch>[];
    final seen = <String>{};
    for (final tournament in tournaments) {
      for (final match in tournament.matches) {
        matches.add(_LiveMatch(day: tournament, match: match));
        seen.add(match.id);
      }
    }
    for (final score in scores.values) {
      if (isLegacyJcpl3MatchId(score.matchId)) continue;
      if (!score.isWeekendMatch || seen.contains(score.matchId)) continue;
      matches.add(
        _LiveMatch(
          day: Tournament(
            id: 'weekend',
            name: score.dayName ?? 'Weekend',
            matches: const [],
          ),
          match: MatchInfo(
            id: score.matchId,
            name: '${score.team1} vs ${score.team2}',
            date: score.dayName ?? '',
            questionFile: 'assets/config/prediction_bank.json',
            time: score.matchTime,
            category: 'weekend',
          ),
        ),
      );
    }
    return matches;
  }

  Map<String, LiveScore> _linkedScores(
    List<_LiveMatch> matches,
    Map<String, LiveScore> scores,
  ) {
    return linkLiveScores(
      [
        for (final item in matches)
          LiveFixtureRef(
            id: item.match.id,
            team1: _teamsOf(item.match).$1,
            team2: _teamsOf(item.match).$2,
            date: item.match.date,
            time: item.match.time,
          ),
      ],
      scores,
    );
  }

  (String, String) _teamsOf(MatchInfo match) {
    final parts = splitMatchTeams(match.name);
    final team1 = parts.isNotEmpty
        ? parts.first.replaceAll(RegExp(r'\s*\(.*$'), '').trim()
        : match.name;
    final team2 = parts.length > 1
        ? parts[1].replaceAll(RegExp(r'\s*\(.*$'), '').trim()
        : 'TBD';
    return (team1, team2);
  }

  LiveScore _scoreFor(
    _LiveMatch item,
    Map<String, LiveScore> scores, {
    Map<String, LiveScore>? linked,
  }) {
    final existing = linked?[item.match.id] ?? scores[item.match.id];
    if (existing != null) return existing;
    final teams = _teamsOf(item.match);
    final team1 = teams.$1;
    final team2 = teams.$2;
    final isCricHeroes = item.match.id.startsWith('ch-');
    return LiveScore(
      matchId: item.match.id,
      team1: team1,
      team2: team2,
      dayName: item.day.name,
      matchTime: item.match.time,
      source: isCricHeroes ? 'cricheroes' : null,
      cricheroesMatchId: isCricHeroes
          ? int.tryParse(item.match.id.replaceFirst('ch-', ''))
          : null,
    );
  }

  _LiveMatch _matchFromScore(LiveScore score, {CricHeroesFeedMatch? feed}) {
    return _LiveMatch(
      day: Tournament(
        id: 'cricheroes',
        name: score.dayName ?? feed?.label ?? 'CricHeroes',
        matches: const [],
      ),
      match: MatchInfo(
        id: score.matchId,
        name: '${score.team1} vs ${score.team2}',
        date: DateTime.now().toIso8601String(),
        questionFile: 'assets/config/prediction_bank.json',
        time: score.matchTime,
        category: 'cricheroes',
      ),
    );
  }

  void _ensureCricHeroesMatches(
    List<_LiveMatch> matches,
    Map<String, LiveScore> scores, {
    Map<String, LiveScore> linked = const {},
  }) {
    final seenIds = {
      ...matches.map((item) => item.match.id),
      ...linked.values.map((score) => score.matchId),
    };
    final feed = _testFeed;
    if (feed != null && !seenIds.contains(feed.matchId)) {
      final score = scores[feed.matchId] ??
          _scoreFor(
            _LiveMatch(
              day: Tournament(
                id: 'cricheroes',
                name: feed.label ?? 'CricHeroes',
                matches: const [],
              ),
              match: MatchInfo(
                id: feed.matchId,
                name: feed.label ?? 'CricHeroes match',
                date: DateTime.now().toIso8601String(),
                questionFile: 'assets/config/prediction_bank.json',
                category: 'cricheroes',
              ),
            ),
            scores,
          );
      matches.insert(0, _matchFromScore(score, feed: feed));
      seenIds.add(feed.matchId);
    }
    for (final score in scores.values) {
      if (isLegacyJcpl3MatchId(score.matchId)) continue;
      if (!score.isCricHeroes || seenIds.contains(score.matchId)) continue;
      seenIds.add(score.matchId);
      matches.add(_matchFromScore(score));
    }
  }

  Future<void> _resetMatch(LiveScore score) async {
    final label = '${score.team1} vs ${score.team2}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset match?'),
        content: Text(
          'Delete live score data for $label? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _removeLiveEntry(score);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reset $label')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not reset match. $e')),
      );
    }
  }

  Future<void> _deleteMatch(LiveScore score) async {
    final label = '${score.team1} vs ${score.team2}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete live match?'),
        content: Text(
          'Remove $label from live matches? The score entry will be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _removeLiveEntry(score);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Deleted $label')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete match. $e')),
      );
    }
  }

  Future<void> _removeLiveEntry(LiveScore score) async {
    final feedId = _testFeed?.cricheroesMatchId;
    final selected = score.cricheroesMatchId != null &&
        score.cricheroesMatchId == feedId;
    if (selected || score.isCricHeroes) {
      _feedSub?.cancel();
      _feedSub = null;
      _pollingMatchId = null;
      _localFeedScore = null;
    }
    if (selected) {
      await _cricheroes.clearSelectedMatch(matchId: score.cricheroesMatchId);
    }
    await _scoreService.deleteScore(score.matchId);
    if (mounted) {
      setState(() {
        if (selected) _liveConfig = _cricheroes.currentConfig;
      });
    }
  }

  Future<void> _selectCricHeroesMatch(CricHeroesSearchMatch match) async {
    final config = await _cricheroes.saveSelectedMatch(match.toFeed());
    if (!mounted) return;
    setState(() => _liveConfig = config);
    _syncFeedPoller();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Live scoring set to ${match.team1} vs ${match.team2}')),
    );
  }

  void _openMatch(_LiveMatch item, LiveScore score) {
    final match = score.matchId == item.match.id
        ? item.match
        : MatchInfo(
            id: score.matchId,
            name: item.match.name,
            date: item.match.date,
            questionFile: item.match.questionFile,
            time: item.match.time,
            category: item.match.category,
          );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MatchScoreboardScreen(
          match: match,
          dayName: score.dayName ?? item.day.name,
          initial: score,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final game = Provider.of<GameProvider>(context);
    final isAdmin = Provider.of<AdminProvider>(context).isAdmin;

    if (!game.tournamentsLoaded || !_configLoaded) {
      return const Center(child: CircularProgressIndicator());
    }

    return StreamBuilder<Map<String, LiveScore>>(
      stream: _scoreService.watchScores(),
      builder: (context, snapshot) {
        final scores = Map<String, LiveScore>.from(snapshot.data ?? {});
        final localFeed = _localFeedScore;
        if (localFeed != null) {
          scores[localFeed.matchId] = localFeed;
        }
        final sourceMatches = _allMatches(game.tournaments, scores);
        final linked = _linkedScores(sourceMatches, scores);
        final matches = sourceMatches.where((item) {
          final score = _scoreFor(item, scores, linked: linked);
          if (score.isWeekendMatch && !isAdmin) return false;
          if (_filter == 'all') return true;
          return score.status == _filter;
        }).toList();

        _ensureCricHeroesMatches(matches, scores, linked: linked);

        matches.sort((a, b) {
          final aScore = _scoreFor(a, scores, linked: linked);
          final bScore = _scoreFor(b, scores, linked: linked);
          const order = {'live': 0, 'upcoming': 1, 'completed': 2};
          final as = order[aScore.status] ?? 3;
          final bs = order[bScore.status] ?? 3;
          if (as != bs) return as.compareTo(bs);
          return a.match.date.compareTo(b.match.date);
        });

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FilterChip(
                      label: 'All',
                      selected: _filter == 'all',
                      onTap: () => setState(() => _filter = 'all'),
                    ),
                    _FilterChip(
                      label: 'Live',
                      selected: _filter == 'live',
                      color: Colors.red,
                      onTap: () => setState(() => _filter = 'live'),
                    ),
                    _FilterChip(
                      label: 'Upcoming',
                      selected: _filter == 'upcoming',
                      onTap: () => setState(() => _filter = 'upcoming'),
                    ),
                    _FilterChip(
                      label: 'Completed',
                      selected: _filter == 'completed',
                      onTap: () => setState(() => _filter = 'completed'),
                    ),
                  ],
                ),
              ),
            ),
            if (_testFeed != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  'Live scoring: ${_testFeed!.label ?? 'CricHeroes match ${_testFeed!.cricheroesMatchId}'}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            if (isAdmin && _filter == 'all')
              CricHeroesMatchSearch(
                service: _cricheroes,
                selected: _testFeed,
                onSelect: _selectCricHeroesMatch,
              ),
            Expanded(
              child: _buildMatchList(
                theme: theme,
                isAdmin: isAdmin,
                matches: matches,
                scores: scores,
                linked: linked,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMatchList({
    required ThemeData theme,
    required bool isAdmin,
    required List<_LiveMatch> matches,
    required Map<String, LiveScore> scores,
    required Map<String, LiveScore> linked,
  }) {
    if (matches.isEmpty) {
      return Center(
        child: Text(
          'No matches to show',
          style: theme.textTheme.bodyLarge?.copyWith(color: Colors.grey[600]),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: matches.length,
      itemBuilder: (context, index) {
        final item = matches[index];
        final score = _scoreFor(item, scores, linked: linked);
        return _ScoreCard(
          dayName: item.day.name,
          match: item.match,
          score: score,
          isAdmin: isAdmin,
          onOpen: () => _openMatch(item, score),
          onReset: isAdmin ? () => _resetMatch(score) : null,
          onDelete: isAdmin ? () => _deleteMatch(score) : null,
        );
      },
    );
  }
}

class _LiveMatch {
  final Tournament day;
  final MatchInfo match;
  _LiveMatch({required this.day, required this.match});
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = color ?? theme.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        selectedColor: active.withOpacity(0.2),
        labelStyle: TextStyle(
          color: selected ? active : Colors.grey[700],
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ScoreCard extends StatelessWidget {
  final String dayName;
  final MatchInfo match;
  final LiveScore score;
  final bool isAdmin;
  final VoidCallback onOpen;
  final VoidCallback? onReset;
  final VoidCallback? onDelete;

  const _ScoreCard({
    required this.dayName,
    required this.match,
    required this.score,
    required this.isAdmin,
    required this.onOpen,
    this.onReset,
    this.onDelete,
  });

  Color _statusColor() {
    switch (score.status) {
      case 'live':
        return Colors.red;
      case 'completed':
        return Colors.green;
      default:
        return Colors.orange;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = _statusColor();
    final inn = score.liveInnings;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onOpen,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
              Row(
                children: [
                  Text(
                    dayName,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  if (match.time != null)
                    Text(
                      match.time!,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: Colors.grey[600]),
                    ),
                  const SizedBox(width: 8),
                  if (score.isCricHeroes) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.teal.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.teal.shade200),
                      ),
                      child: Text(
                        'CRICHEROES',
                        style: TextStyle(
                          color: Colors.teal.shade800,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
              _teamRow(
                score.team1,
                score.team1ScoreLine,
                batting: score.status == 'live' && score.battingSide == 1,
              ),
              const SizedBox(height: 8),
              _teamRow(
                score.team2,
                score.team2ScoreLine,
                batting: score.status == 'live' && score.battingSide == 2,
              ),
              if (inn != null && score.isLive) ...[
                const SizedBox(height: 8),
                Text(
                  '${inn.striker} ${inn.batterNamed(inn.striker)?.runs ?? 0}*  •  ${inn.currentBowler}',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: Colors.grey[700]),
                ),
              ],
              if (score.result != null && score.result!.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  score.result!,
                  style: TextStyle(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                score.isCricHeroes
                    ? 'Open live CricHeroes scorecard'
                    : isAdmin
                        ? 'Open scoreboard to score'
                        : 'Open full scorecard',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: Colors.grey[500]),
              ),
            ],
          ),
        ),
          ),
          if (isAdmin && (onReset != null || onDelete != null))
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (onReset != null)
                      TextButton.icon(
                        onPressed: onReset,
                        icon: const Icon(Icons.restart_alt, size: 18),
                        label: const Text('Reset'),
                      ),
                    if (onDelete != null)
                      TextButton.icon(
                        onPressed: onDelete,
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: const Text('Delete'),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.red.shade700,
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _teamRow(String name, String scoreLine, {required bool batting}) {
    return Row(
      children: [
        if (batting)
          const Padding(
            padding: EdgeInsets.only(right: 6),
            child: Icon(Icons.sports_cricket, size: 16, color: Colors.red),
          ),
        Expanded(
          child: Text(
            name,
            style: TextStyle(
              fontWeight: batting ? FontWeight.w800 : FontWeight.w600,
              fontSize: 15,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Text(
          scoreLine,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ],
    );
  }
}
