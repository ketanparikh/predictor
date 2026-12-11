import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/player_stats.dart';
import '../../models/live_score.dart';
import '../../services/live_score_service.dart';
import '../../services/player_stats_service.dart';
import '../../services/season_live_stats.dart';
import '../../services/tournament_stats_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_page.dart';
import 'player_stats_screen.dart';
import 'stats_table.dart';
import 'tournament_stats_screen.dart';

enum StatsCategory {
  all('All', 'JCPL 4 players with JCPL Season 1–3 stats only', Icons.groups, AppTheme.primaryColor),
  mens('Mens', 'JCPL 4 men · JCPL tournament stats only', Icons.man, AppTheme.electricBlue),
  womens('Womens', 'JCPL 4 women · JCPL tournament stats only', Icons.woman,
      AppTheme.accentColor),
  boys('Boys', 'JCPL 4 boys · JCPL tournament stats only', Icons.boy, AppTheme.cricketOrange),
  girls('Girls', 'JCPL 4 girls · JCPL tournament stats only', Icons.girl,
      AppTheme.secondaryColor),
  tournament('Tournament', 'JCPL season scorecards and leaders',
      Icons.emoji_events, AppTheme.primaryColor);

  final String label;
  final String subtitle;
  final IconData icon;
  final Color color;

  const StatsCategory(this.label, this.subtitle, this.icon, this.color);
}

class StatsTab extends StatelessWidget {
  const StatsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 12),
          child: Text(
            'STATS',
            style: GoogleFonts.barlowCondensed(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
              color: AppTheme.primaryColor,
            ),
          ),
        ),
        _HubCard(
          title: 'JCPL Season 4',
          subtitle: 'Mens, Womens, Boys and Girls',
          icon: Icons.emoji_events,
          color: AppTheme.primaryColor,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const Season4StatsScreen()),
          ),
        ),
        _HubCard(
          title: 'Past JCPL Tournaments',
          subtitle: 'Season 1, Season 2, Season 3 and Season 1–3',
          icon: Icons.history,
          color: AppTheme.secondaryColor,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const PastTournamentsScreen()),
          ),
        ),
      ],
    );
  }
}

class Season4StatsScreen extends StatelessWidget {
  const Season4StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GameAppBar(title: 'JCPL Season 4'),
      body: FutureBuilder<List<PlayerStats>>(
        future: PlayerStatsService.load(),
        builder: (context, snapshot) {
          final players = snapshot.data ?? const <PlayerStats>[];
          final categories = [
            StatsCategory.mens,
            StatsCategory.womens,
            StatsCategory.boys,
            StatsCategory.girls,
          ];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final category in categories)
                _StatsCategoryCard(
                  category: category,
                  count: PlayerStatsService.inCategory(
                    players,
                    category.label,
                    '',
                  ).length,
                  subtitle: 'Season stats from live scores',
                  fromLiveScores: true,
                ),
            ],
          );
        },
      ),
    );
  }
}

class PastTournamentsScreen extends StatelessWidget {
  const PastTournamentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GameAppBar(title: 'Past JCPL Tournaments'),
      body: FutureBuilder(
        future: TournamentStatsService.loadCatalog(),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text('Could not load seasons: ${snapshot.error}'),
            );
          }
          final seasons = snapshot.data!.seasons
              .where((season) => season.id != '4')
              .toList();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final season in seasons)
                _HubCard(
                  title: season.label,
                  subtitle: season.subtitle,
                  icon: Icons.emoji_events,
                  color: AppTheme.primaryColor,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => TournamentSeasonScreen(season: season),
                    ),
                  ),
                ),
              _HubCard(
                title: 'Season 1–3',
                subtitle: 'Combined JCPL stats from Season 1, 2 and 3',
                icon: Icons.stacked_bar_chart,
                color: AppTheme.electricBlue,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const SeasonOneToThreeScreen(),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class SeasonOneToThreeScreen extends StatelessWidget {
  const SeasonOneToThreeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GameAppBar(title: 'Season 1–3'),
      body: FutureBuilder<List<PlayerStats>>(
        future: PlayerStatsService.load(),
        builder: (context, snapshot) {
          final count = PlayerStatsService.inCategory(
            snapshot.data ?? const <PlayerStats>[],
            StatsCategory.all.label,
            '',
          ).length;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _StatsCategoryCard(
                category: StatsCategory.all,
                count: count,
                title: 'All Stats',
              ),
            ],
          );
        },
      ),
    );
  }
}

class _HubCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _HubCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 30),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.barlowCondensed(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.grey.shade500),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsCategoryCard extends StatelessWidget {
  final StatsCategory category;
  final int? count;
  final String? title;
  final String? subtitle;
  final bool fromLiveScores;

  const _StatsCategoryCard({
    required this.category,
    this.count,
    this.title,
    this.subtitle,
    this.fromLiveScores = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => StatsCategoryScreen(
              category: category,
              fromLiveScores: fromLiveScores,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          child: Row(
            children: [
              if (category == StatsCategory.tournament) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: category.color.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(category.icon, color: category.color, size: 30),
                ),
                const SizedBox(width: 16),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title ?? category.label,
                      style: GoogleFonts.barlowCondensed(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      count == null
                          ? (subtitle ?? category.subtitle)
                          : '$count players · ${subtitle ?? category.subtitle}',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.grey.shade500),
            ],
          ),
        ),
      ),
    );
  }
}

class StatsCategoryScreen extends StatefulWidget {
  final StatsCategory category;
  final bool fromLiveScores;

  const StatsCategoryScreen({
    super.key,
    required this.category,
    this.fromLiveScores = false,
  });

  @override
  State<StatsCategoryScreen> createState() => _StatsCategoryScreenState();
}

class _StatsCategoryScreenState extends State<StatsCategoryScreen> {
  final _search = TextEditingController();
  late Future<List<PlayerStats>> _future;
  late Stream<Map<String, LiveScore>> _scores;

  @override
  void initState() {
    super.initState();
    _future = PlayerStatsService.load();
    _scores = LiveScoreService().watchScores();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.category == StatsCategory.tournament) {
      return const TournamentStatsScreen();
    }

    return Scaffold(
      appBar: _appBar(),
      body: FutureBuilder<List<PlayerStats>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Could not load stats: ${snapshot.error}'));
          }
          final roster = snapshot.data ?? const <PlayerStats>[];
          if (!widget.fromLiveScores) {
            return _playerTable(
              PlayerStatsService.inCategory(
                roster,
                widget.category.label,
                _search.text,
              ),
            );
          }
          return StreamBuilder<Map<String, LiveScore>>(
            stream: _scores,
            builder: (context, scoreSnap) {
              final season = SeasonLiveStats.apply(
                roster,
                scoreSnap.data?.values ?? const <LiveScore>[],
              );
              return _playerTable(
                PlayerStatsService.inCategory(
                  season,
                  widget.category.label,
                  _search.text,
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _playerTable(List<PlayerStats> players) {
    final caption = widget.fromLiveScores
        ? '${players.length} player${players.length == 1 ? '' : 's'} · A–Z · Season 4 stats from live scores'
        : '${players.length} player${players.length == 1 ? '' : 's'} · A–Z · JCPL Seasons 1–3 stats only';
    return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search a player',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _search.clear();
                              setState(() {});
                            },
                          ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  caption,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = math.max(constraints.maxWidth, 640.0);
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: width,
                        height: constraints.maxHeight,
                        child: Column(
                          children: [
                            const StatsTableHeader(),
                            Expanded(
                              child: players.isEmpty
                                  ? Center(
                                      child: Text(
                                        _search.text.trim().isEmpty
                                            ? 'No players in this category'
                                            : 'No player matching "${_search.text.trim()}"',
                                        style: TextStyle(
                                            color: Colors.grey.shade600),
                                      ),
                                    )
                                  : ListView.builder(
                                      itemCount: players.length,
                                      itemBuilder: (context, i) {
                                        final player = players[i];
                                        return StatsTableRow(
                                          player: player,
                                          striped: i.isOdd,
                                          subtitle: widget.category ==
                                                  StatsCategory.all
                                              ? player.category
                                              : player.skill,
                                          onTap: () =>
                                              Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  PlayerStatsScreen(
                                                player: player,
                                                sourceNote: widget.fromLiveScores
                                                    ? 'Season 4 stats from live scores. Figures update as each match is scored.'
                                                    : 'Source: JCPL Seasons 1–3 tournament stats only. Outside tournaments are excluded.',
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
    );
  }

  PreferredSizeWidget _appBar() {
    return GameAppBar(title: '${widget.category.label} Stats');
  }
}
