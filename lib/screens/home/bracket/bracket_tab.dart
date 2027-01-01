import 'package:flutter/material.dart';

import '../../../services/bracket_seed.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/game_page.dart';
import 'bracket_leaderboard_screen.dart';
import 'bracket_play_screen.dart';
import 'bracket_rules_dialog.dart';

class BracketTab extends StatefulWidget {
  const BracketTab({super.key});

  @override
  State<BracketTab> createState() => _BracketTabState();
}

class _BracketTabState extends State<BracketTab> {
  Map<String, int> _matchCounts = {};
  Map<String, int> _teamCounts = {};

  @override
  void initState() {
    super.initState();
    _loadCounts();
  }

  Future<void> _loadCounts() async {
    try {
      final schedule = await loadBracketSchedule();
      if (!mounted) return;
      setState(() {
        _matchCounts = {
          for (final entry in schedule.matches.entries)
            entry.key: entry.value.length,
        };
        _teamCounts = {
          for (final entry in schedule.seed.entries)
            entry.key: entry.value.length,
        };
      });
    } catch (_) {}
  }

  void _open(BuildContext context, {required String title, required Widget body}) {
    pushGamePage(context, title: title, body: body);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
          decoration: BoxDecoration(
            gradient: AppTheme.stadiumGradient,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: AppTheme.midnight.withValues(alpha: 0.22),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'JCPL 4 BRACKET',
                style: TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                  fontSize: 12,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Pick every winner.\nWatch the board move.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _RuleChip(label: 'Correct +10', color: Color(0xFF00E676)),
                  _RuleChip(label: 'Wrong −5', color: Color(0xFFFF8A80)),
                  _RuleChip(label: 'All categories', color: Color(0xFFFFD54F)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _HubTile(
          icon: Icons.sports_cricket,
          title: "Men's",
          subtitle: _subtitle('mens', 'Groups A and B, then knockout'),
          colors: const [Color(0xFF1565C0), Color(0xFF0D47A1)],
          onTap: () => _open(
            context,
            title: "Men's Bracket",
            body: const BracketPlayScreen(categoryId: 'mens'),
          ),
        ),
        const SizedBox(height: 12),
        _HubTile(
          icon: Icons.sports_cricket,
          title: "Women's",
          subtitle: _subtitle('womens', 'League matches, then the final'),
          colors: const [Color(0xFFAD1457), Color(0xFF880E4F)],
          onTap: () => _open(
            context,
            title: "Women's Bracket",
            body: const BracketPlayScreen(categoryId: 'womens'),
          ),
        ),
        const SizedBox(height: 12),
        _HubTile(
          icon: Icons.sports_cricket,
          title: 'Boys',
          subtitle: _subtitle('boys', 'League matches, then the final'),
          colors: const [Color(0xFF2E7D32), Color(0xFF1B5E20)],
          onTap: () => _open(
            context,
            title: 'Boys Bracket',
            body: const BracketPlayScreen(categoryId: 'boys'),
          ),
        ),
        const SizedBox(height: 12),
        _HubTile(
          icon: Icons.sports_cricket,
          title: 'Girls',
          subtitle: _subtitle('girls', 'League matches'),
          colors: const [Color(0xFF6A1B9A), Color(0xFF4A148C)],
          onTap: () => _open(
            context,
            title: 'Girls Bracket',
            body: const BracketPlayScreen(categoryId: 'girls'),
          ),
        ),
        const SizedBox(height: 12),
        _HubTile(
          icon: Icons.emoji_events,
          title: 'Leaderboard',
          subtitle: 'Live totals from every category',
          colors: const [Color(0xFFF59E0B), Color(0xFFB45309)],
          onTap: () => _open(
            context,
            title: 'Bracket Leaderboard',
            body: const BracketLeaderboardScreen(),
          ),
        ),
        const SizedBox(height: 12),
        _HubTile(
          icon: Icons.rule,
          title: 'Rules',
          subtitle: 'How picks, scoring, and locks work',
          colors: const [Color(0xFF2563EB), Color(0xFF1D4ED8)],
          onTap: () => showBracketRulesDialog(context),
        ),
      ],
    );
  }

  String _subtitle(String category, String fallback) {
    final matches = _matchCounts[category];
    final teams = _teamCounts[category];
    if (matches == null || teams == null) return fallback;
    return '$teams teams  •  $matches matches';
  }
}

class _RuleChip extends StatelessWidget {
  final String label;
  final Color color;

  const _RuleChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _HubTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final List<Color> colors;
  final VoidCallback onTap;

  const _HubTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors,
            ),
            boxShadow: [
              BoxShadow(
                color: colors.last.withValues(alpha: 0.28),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: Colors.white, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 26),
            ],
          ),
        ),
      ),
    );
  }
}
