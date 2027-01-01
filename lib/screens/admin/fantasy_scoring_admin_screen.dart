import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/fantasy_scoring_rules.dart';
import '../../providers/game_provider.dart';
import '../../services/fantasy_reconcile_service.dart';
import '../../services/fantasy_scoring_service.dart';
import '../../services/live_scorecard_feed.dart';

class FantasyScoringAdminScreen extends StatefulWidget {
  const FantasyScoringAdminScreen({super.key});

  @override
  State<FantasyScoringAdminScreen> createState() =>
      _FantasyScoringAdminScreenState();
}

class _FantasyScoringAdminScreenState extends State<FantasyScoringAdminScreen> {
  final _scoring = FantasyScoringService();
  final _reconcile = FantasyReconcileService();
  final _controllers = <String, TextEditingController>{};
  bool _loading = true;
  bool _saving = false;
  bool _reconciling = false;

  static const _fields = [
    ('run', 'Each run'),
    ('milestone10', '10 runs bonus'),
    ('milestone20', '20 runs bonus'),
    ('milestone30', '30 runs bonus'),
    ('milestone50', '50 runs bonus'),
    ('duck', 'Duck'),
    ('dotBall', 'Dot ball'),
    ('wicket', 'Each wicket'),
    ('wicket2', '2 wickets bonus'),
    ('wicket3', '3 wickets bonus'),
    ('wicket4', '4 wickets bonus'),
    ('wicket5', '5 wickets bonus'),
    ('maiden', 'Maiden'),
    ('catchPoints', 'Catch'),
    ('catch3Bonus', '3 catches bonus'),
    ('stumping', 'Stumping'),
    ('runOut', 'Run out'),
    ('captainMultiplier', 'Captain multiplier'),
    ('viceCaptainMultiplier', 'Vice-captain multiplier'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final rules = await _scoring.loadRules();
    if (!mounted) return;
    final values = rules.toMap();
    for (final field in _fields) {
      _controllers[field.$1] = TextEditingController(
        text: _format(values[field.$1] as num? ?? 0),
      );
    }
    setState(() => _loading = false);
  }

  String _format(num value) =>
      value == value.roundToDouble() ? value.toStringAsFixed(0) : '$value';

  FantasyScoringRules? _readRules() {
    final values = <String, double>{};
    for (final field in _fields) {
      final parsed = double.tryParse(_controllers[field.$1]!.text.trim());
      if (parsed == null) return null;
      values[field.$1] = parsed;
    }
    return FantasyScoringRules.fromMap(values);
  }

  Future<void> _save() async {
    final rules = _readRules();
    if (rules == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a number for every scoring field')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await _scoring.saveRules(rules);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fantasy scoring rules saved')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save scoring rules: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _reconcileCompleted() async {
    final rules = _readRules() ?? await _scoring.loadRules();
    if (!mounted) return;
    final game = Provider.of<GameProvider>(context, listen: false);
    setState(() => _reconciling = true);
    try {
      if (!game.tournamentsLoaded) await game.loadTournaments();
      final fixtures = [
        for (final day in game.tournaments) ...day.matches,
      ];
      final scores = await LiveScorecardFeed().watch().first;
      final count = await _reconcile.reconcileCompleted(
        fixtures: fixtures,
        scores: scores,
        rules: rules,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reconciled $count fantasy teams')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not reconcile fantasy scores: $e')),
      );
    } finally {
      if (mounted) setState(() => _reconciling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Fantasy scoring')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Admins can change these point values while the tournament is running. Live Fantasy totals use the saved values immediately.',
                ),
                const SizedBox(height: 16),
                for (final field in _fields)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextField(
                      controller: _controllers[field.$1],
                      keyboardType: const TextInputType.numberWithOptions(
                        signed: true,
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: field.$2,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Saving...' : 'Save scoring rules'),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _reconciling ? null : _reconcileCompleted,
                  child: Text(
                    _reconciling
                        ? 'Reconciling...'
                        : 'Reconcile completed matches',
                  ),
                ),
              ],
            ),
    );
  }
}
