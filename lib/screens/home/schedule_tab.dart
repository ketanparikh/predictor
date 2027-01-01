import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/live_score.dart';
import '../../providers/admin_provider.dart';
import '../../services/game_config_service.dart';
import '../../services/live_score_service.dart';
import '../../services/live_match_linker.dart';
import '../../services/points_table_calculator.dart';
import '../../services/tournament_schedule_parser.dart';
import '../../widgets/coming_soon_view.dart';

class _CategoryStyle {
  final String id;
  final String name;
  final Color color;

  const _CategoryStyle(this.id, this.name, this.color);
}

const _categories = <_CategoryStyle>[
  _CategoryStyle('mens', "Men's", Color(0xFF1565C0)),
  _CategoryStyle('womens', "Women's", Color(0xFFAD1457)),
  _CategoryStyle('boys', 'Boys', Color(0xFF2E7D32)),
  _CategoryStyle('girls', 'Girls', Color(0xFFE91E63)),
  _CategoryStyle('events', 'Events', Color(0xFF6A1B9A)),
];

class ScheduleTab extends StatefulWidget {
  final Function(int)? onNavigateToTab;
  final void Function(String category, String teamName)? onOpenTeam;

  const ScheduleTab({super.key, this.onNavigateToTab, this.onOpenTeam});

  @override
  State<ScheduleTab> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleTab> {
  final GameConfigService _config = GameConfigService();
  final LiveScoreService _liveScores = LiveScoreService();
  late final Stream<bool> _publishedStream = _config.watchSchedulePublished();

  TournamentSchedule? _schedule;
  String _venue = 'Trooferz';
  bool _loadingSchedule = true;
  String? _loadError;
  bool _savingPublish = false;

  @override
  void initState() {
    super.initState();
    _loadSchedule();
  }

  Future<void> _loadSchedule() async {
    try {
      final meta =
          await rootBundle.loadString('assets/config/schedule.json');
      final decoded = json.decode(meta);
      if (decoded is Map<String, dynamic>) {
        final tournament = decoded['tournament'];
        if (tournament is Map && tournament['venue'] != null) {
          _venue = '${tournament['venue']}';
        }
      }
    } catch (_) {}

    try {
      final data = await rootBundle.load(TournamentScheduleParser.assetPath);
      final schedule = TournamentScheduleParser.parse(
        data.buffer.asUint8List(),
      );
      if (!mounted) return;
      setState(() {
        _schedule = schedule;
        _loadingSchedule = false;
        _loadError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingSchedule = false;
        _loadError = 'Could not read the tournament schedule.';
      });
    }
  }

  Future<void> _setPublished(bool published) async {
    setState(() => _savingPublish = true);
    try {
      await _config.setSchedulePublished(published);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            published
                ? 'Schedule published. Everyone can see it now.'
                : 'Schedule hidden. Players will see Coming Soon.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update schedule visibility: $e')),
      );
    } finally {
      if (mounted) setState(() => _savingPublish = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = Provider.of<AdminProvider>(context);

    if (admin.loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return StreamBuilder<bool>(
      stream: _publishedStream,
      builder: (context, snapshot) {
        final waiting =
            snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData;
        if (waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final published = snapshot.data == true;
        if (!published && !admin.isAdmin) {
          return const ComingSoonView(
            title: 'Coming Soon',
            message: 'Fixtures and the points table will be published shortly.',
            icon: Icons.calendar_month,
          );
        }

        if (_loadingSchedule) {
          return const Center(child: CircularProgressIndicator());
        }

        if (_loadError != null || _schedule == null) {
          return Center(child: Text(_loadError ?? 'Schedule unavailable'));
        }

        return Column(
          children: [
            if (admin.isAdmin)
              _PublishBar(
                published: published,
                saving: _savingPublish,
                onChanged: _setPublished,
              ),
            _buildHeader(context, _schedule!),
            Expanded(child: _buildTabs(context, _schedule!)),
          ],
        );
      },
    );
  }

  Widget _buildTabs(BuildContext context, TournamentSchedule schedule) {
    final theme = Theme.of(context);
    final fixtureCategories = _categories
        .where((c) => schedule.fixturesFor(c.id).isNotEmpty)
        .toList();
    final pointsCategories = _categories
        .where((c) =>
            c.id != 'events' &&
            schedule.teams.any((t) => t.category == c.id))
        .toList();

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Container(
            color: theme.colorScheme.primary.withValues(alpha: 0.05),
            child: TabBar(
              labelColor: theme.colorScheme.primary,
              unselectedLabelColor: Colors.grey,
              indicatorColor: theme.colorScheme.primary,
              indicatorWeight: 3,
              tabs: const [
                Tab(text: 'Groups'),
                Tab(text: 'Points Table'),
                Tab(text: 'Fixtures'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _GroupsView(
                  teams: schedule.teams,
                  onOpenTeam: widget.onOpenTeam,
                ),
                _PointsView(
                  categories: pointsCategories,
                  seed: _seedPoints(schedule.teams),
                  liveScores: _liveScores,
                  leagueFixtures: _leagueFixtures(schedule),
                ),
                _FixturesView(
                  categories: fixtureCategories,
                  schedule: schedule,
                  onOpenTeam: widget.onOpenTeam,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Map<String, List<Map<String, dynamic>>> _seedPoints(List<ScheduleTeam> teams) {
    final seed = <String, List<Map<String, dynamic>>>{};
    for (final team in teams) {
      seed.putIfAbsent(team.category, () => []).add({
        'name': team.name,
        'group': team.group,
        'played': 0,
        'won': 0,
        'lost': 0,
        'nrr': 0.0,
        'points': 0,
      });
    }
    return seed;
  }

  Map<String, List<LiveFixtureRef>> _leagueFixtures(
    TournamentSchedule schedule,
  ) {
    final fixtures = <String, List<LiveFixtureRef>>{};
    for (final fixture in schedule.fixtures) {
      if (fixture.team2.trim().isEmpty) continue;
      if (fixture.category != 'mens' &&
          fixture.category != 'womens' &&
          fixture.category != 'boys' &&
          fixture.category != 'girls') {
        continue;
      }
      fixtures.putIfAbsent(fixture.category, () => []).add(
            LiveFixtureRef(
              id: fixture.id,
              team1: fixture.team1,
              team2: fixture.team2,
              date: fixture.date,
              time: fixture.time,
            ),
          );
    }
    return fixtures;
  }

  Widget _buildHeader(BuildContext context, TournamentSchedule schedule) {
    final theme = Theme.of(context);
    final dates = schedule.fixtures.map((f) => f.date).where((d) => d.isNotEmpty).toList()
      ..sort();
    String range = '';
    if (dates.isNotEmpty) {
      final start = DateFormat('dd MMM yyyy').format(DateTime.parse(dates.first));
      final end = DateFormat('dd MMM yyyy').format(DateTime.parse(dates.last));
      range = '$start - $end';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            theme.colorScheme.primary,
            theme.colorScheme.secondary,
          ],
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.calendar_month, color: Colors.white, size: 28),
              const SizedBox(width: 12),
              Text(
                'Schedule',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          if (range.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                range,
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
            ),
          ],
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.location_on, color: Colors.white70, size: 16),
              const SizedBox(width: 4),
              Text(
                _venue,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PublishBar extends StatelessWidget {
  final bool published;
  final bool saving;
  final ValueChanged<bool> onChanged;

  const _PublishBar({
    required this.published,
    required this.saving,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final color = published ? const Color(0xFF1B5E20) : const Color(0xFFE65100);
    return Material(
      color: published ? const Color(0xFFE8F5E9) : const Color(0xFFFFF3E0),
      child: SwitchListTile(
        secondary: saving
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(
                published ? Icons.public : Icons.visibility_off,
                color: color,
              ),
        title: Text(
          published ? 'Schedule is published' : 'Schedule is hidden',
          style: TextStyle(fontWeight: FontWeight.w700, color: color),
        ),
        subtitle: Text(
          published
              ? 'Everyone can see groups, points, and fixtures.'
              : 'Players see Coming Soon until you publish.',
        ),
        value: published,
        onChanged: saving ? null : onChanged,
      ),
    );
  }
}

class _GroupsView extends StatelessWidget {
  final List<ScheduleTeam> teams;
  final void Function(String category, String teamName)? onOpenTeam;

  const _GroupsView({required this.teams, this.onOpenTeam});

  @override
  Widget build(BuildContext context) {
    final sections = <_GroupSectionData>[
      _GroupSectionData(
        "Men's Group A",
        teams.where((t) => t.category == 'mens' && t.group == 'A').toList(),
        Colors.blue,
      ),
      _GroupSectionData(
        "Men's Group B",
        teams.where((t) => t.category == 'mens' && t.group == 'B').toList(),
        Colors.green,
      ),
      _GroupSectionData(
        "Women's",
        teams.where((t) => t.category == 'womens').toList(),
        const Color(0xFFAD1457),
      ),
      _GroupSectionData(
        'Boys',
        teams.where((t) => t.category == 'boys').toList(),
        const Color(0xFF2E7D32),
      ),
      _GroupSectionData(
        'Girls',
        teams.where((t) => t.category == 'girls').toList(),
        const Color(0xFFE91E63),
      ),
    ].where((s) => s.teams.isNotEmpty).toList();

    if (sections.isEmpty) {
      return const Center(child: Text('No groups in the schedule yet'));
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (var i = 0; i < sections.length; i++) ...[
          if (i > 0) const SizedBox(height: 20),
          _GroupSection(data: sections[i], onOpenTeam: onOpenTeam),
        ],
      ],
    );
  }
}

class _GroupSectionData {
  final String title;
  final List<ScheduleTeam> teams;
  final Color color;

  const _GroupSectionData(this.title, this.teams, this.color);
}

class _GroupSection extends StatelessWidget {
  final _GroupSectionData data;
  final void Function(String category, String teamName)? onOpenTeam;

  const _GroupSection({required this.data, this.onOpenTeam});

  @override
  Widget build(BuildContext context) {
    final color = data.color;
    final badge = data.title.split(' ').last;
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    badge.isEmpty ? '?' : badge.characters.first.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data.title,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: color,
                        ),
                      ),
                      Text(
                        '${data.teams.length} Teams',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                for (final team in data.teams)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: onOpenTeam == null
                            ? null
                            : () => onOpenTeam!(team.category, team.name),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: color.withValues(alpha: 0.2)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  team.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.arrow_forward_ios,
                                size: 16,
                                color: color.withValues(alpha: 0.45),
                              ),
                            ],
                          ),
                        ),
                      ),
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

class _PointsView extends StatelessWidget {
  final List<_CategoryStyle> categories;
  final Map<String, List<Map<String, dynamic>>> seed;
  final LiveScoreService liveScores;
  final Map<String, List<LiveFixtureRef>> leagueFixtures;

  const _PointsView({
    required this.categories,
    required this.seed,
    required this.liveScores,
    required this.leagueFixtures,
  });

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) {
      return const Center(child: Text('No points table available'));
    }
    final theme = Theme.of(context);
    return StreamBuilder<Map<String, LiveScore>>(
      stream: liveScores.watchScores(),
      builder: (context, snapshot) {
        final tables = PointsTableCalculator.merge(
          seedByCategory: seed,
          scores: snapshot.data?.values ?? const [],
          leagueFixtures: leagueFixtures,
        );
        final hasLiveResults =
            (snapshot.data?.values ?? const []).any((s) => s.isComplete);
        return DefaultTabController(
          length: categories.length,
          child: Column(
            children: [
              Container(
                color: theme.colorScheme.primary.withValues(alpha: 0.05),
                child: TabBar(
                  isScrollable: true,
                  labelColor: theme.colorScheme.primary,
                  unselectedLabelColor: Colors.grey,
                  indicatorColor: theme.colorScheme.primary,
                  tabs: [for (final cat in categories) Tab(text: cat.name)],
                ),
              ),
              if (hasLiveResults)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: Text(
                    'Updated from completed live matches',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.grey[700],
                    ),
                  ),
                ),
              Expanded(
                child: TabBarView(
                  children: [
                    for (final cat in categories)
                      _PointsCategory(
                        categoryId: cat.id,
                        teams: tables[cat.id] ?? const [],
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PointsCategory extends StatelessWidget {
  final String categoryId;
  final List<Map<String, dynamic>> teams;

  const _PointsCategory({required this.categoryId, required this.teams});

  @override
  Widget build(BuildContext context) {
    if (teams.isEmpty) {
      return const Center(child: Text('No points table available'));
    }
    if (categoryId == 'mens') {
      final groupA = teams
          .where((t) => (t['group'] ?? '').toString().toUpperCase() == 'A')
          .toList();
      final groupB = teams
          .where((t) => (t['group'] ?? '').toString().toUpperCase() == 'B')
          .toList();
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (groupA.isNotEmpty) ...[
            Text('Group A', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            _PointsTable(teams: groupA),
            const SizedBox(height: 24),
          ],
          if (groupB.isNotEmpty) ...[
            Text('Group B', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            _PointsTable(teams: groupB),
          ],
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [_PointsTable(teams: teams)],
    );
  }
}

class _PointsTable extends StatelessWidget {
  final List<Map<String, dynamic>> teams;

  const _PointsTable({required this.teams});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Team')),
            DataColumn(label: Text('P')),
            DataColumn(label: Text('W')),
            DataColumn(label: Text('L')),
            DataColumn(label: Text('Pts')),
            DataColumn(label: Text('NRR')),
          ],
          rows: [
            for (final team in teams)
              DataRow(cells: [
                DataCell(Text('${team['name'] ?? ''}')),
                DataCell(Text('${team['played'] ?? 0}')),
                DataCell(Text('${team['won'] ?? 0}')),
                DataCell(Text('${team['lost'] ?? 0}')),
                DataCell(Text('${(team['points'] ?? 0) as num}')),
                DataCell(Text(((team['nrr'] ?? 0) as num).toStringAsFixed(2))),
              ]),
          ],
        ),
      ),
    );
  }
}

class _FixturesView extends StatelessWidget {
  final List<_CategoryStyle> categories;
  final TournamentSchedule schedule;
  final void Function(String category, String teamName)? onOpenTeam;

  const _FixturesView({
    required this.categories,
    required this.schedule,
    this.onOpenTeam,
  });

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) {
      return const Center(child: Text('No fixtures available'));
    }
    final theme = Theme.of(context);
    return DefaultTabController(
      length: categories.length,
      child: Column(
        children: [
          Container(
            color: theme.colorScheme.primary.withValues(alpha: 0.05),
            child: TabBar(
              isScrollable: true,
              labelColor: theme.colorScheme.primary,
              unselectedLabelColor: Colors.grey,
              indicatorColor: theme.colorScheme.primary,
              indicatorWeight: 3,
              tabs: [for (final cat in categories) Tab(text: cat.name)],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                for (final cat in categories)
                  _FixtureList(
                    color: cat.color,
                    fixtures: schedule.fixturesFor(cat.id),
                    onOpenTeam: onOpenTeam,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FixtureList extends StatelessWidget {
  final Color color;
  final List<ScheduleFixture> fixtures;
  final void Function(String category, String teamName)? onOpenTeam;

  const _FixtureList({
    required this.color,
    required this.fixtures,
    this.onOpenTeam,
  });

  @override
  Widget build(BuildContext context) {
    String? lastDate;
    final children = <Widget>[];
    for (final fixture in fixtures) {
      if (fixture.date != lastDate) {
        lastDate = fixture.date;
        children.add(Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 8),
          child: Text(
            _formatDate(fixture.date),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
        ));
      }
      children.add(_FixtureCard(
        fixture: fixture,
        color: color,
        onOpenTeam: onOpenTeam,
      ));
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: children,
    );
  }

  String _formatDate(String date) {
    try {
      return DateFormat('EEEE, MMM dd').format(DateTime.parse(date));
    } catch (_) {
      return date;
    }
  }
}

class _FixtureCard extends StatelessWidget {
  final ScheduleFixture fixture;
  final Color color;
  final void Function(String category, String teamName)? onOpenTeam;

  const _FixtureCard({
    required this.fixture,
    required this.color,
    this.onOpenTeam,
  });

  bool _canOpen(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.toUpperCase() == 'TBD') return false;
    return onOpenTeam != null && !fixture.isCeremony;
  }

  void _open(String name) {
    if (!_canOpen(name)) return;
    onOpenTeam!(fixture.category, name);
  }

  @override
  Widget build(BuildContext context) {
    final ceremony = fixture.isCeremony;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: color.withValues(alpha: 0.06),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    ceremony ? 'Event' : 'Match ${fixture.matchNumber}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
                if (fixture.stage != null &&
                    fixture.stage!.isNotEmpty &&
                    !ceremony) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      fixture.stage!,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ] else
                  const Spacer(),
                Text(
                  fixture.time,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                if (ceremony || fixture.team2.isEmpty)
                  Text(
                    fixture.team1,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: _TeamChip(
                          name: fixture.team1,
                          color: color,
                          onTap: _canOpen(fixture.team1)
                              ? () => _open(fixture.team1)
                              : null,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          'VS',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: color,
                          ),
                        ),
                      ),
                      Expanded(
                        child: _TeamChip(
                          name: fixture.team2,
                          color: color,
                          onTap: _canOpen(fixture.team2)
                              ? () => _open(fixture.team2)
                              : null,
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.location_on, size: 16, color: color.withValues(alpha: 0.8)),
                    const SizedBox(width: 4),
                    Text(
                      fixture.venue,
                      style: TextStyle(
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TeamChip extends StatelessWidget {
  final String name;
  final Color color;
  final VoidCallback? onTap;

  const _TeamChip({required this.name, required this.color, this.onTap});

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? 'T' : name.trim()[0].toUpperCase();
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: color.withValues(alpha: 0.12),
            child: Text(
              initial,
              style: TextStyle(color: color, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            name,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ],
      ),
    );
    if (onTap == null) return chip;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: chip,
      ),
    );
  }
}
