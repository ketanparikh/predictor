import 'package:flutter/material.dart';

import '../../services/cricheroes_live_service.dart';

class CricHeroesMatchSearch extends StatefulWidget {
  final CricHeroesLiveService service;
  final CricHeroesFeedMatch? selected;
  final Future<void> Function(CricHeroesSearchMatch match) onSelect;

  const CricHeroesMatchSearch({
    super.key,
    required this.service,
    required this.selected,
    required this.onSelect,
  });

  @override
  State<CricHeroesMatchSearch> createState() => _CricHeroesMatchSearchState();
}

class _CricHeroesMatchSearchState extends State<CricHeroesMatchSearch> {
  final _query = TextEditingController();
  List<CricHeroesSearchMatch> _results = const [];
  bool _searching = false;
  bool _selecting = false;
  String? _error;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final results = await widget.service.searchMatches(_query.text);
      if (!mounted) return;
      setState(() {
        _results = results;
        _searching = false;
        if (results.isEmpty) {
          _error = _query.text.trim().isEmpty
              ? 'No live CricHeroes matches found'
              : 'No matches found';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _results = const [];
        _error = 'Could not search CricHeroes. $e';
      });
    }
  }

  Future<void> _select(CricHeroesSearchMatch match) async {
    setState(() => _selecting = true);
    try {
      await widget.onSelect(match);
      if (!mounted) return;
      setState(() {
        _selecting = false;
        _results = const [];
      });
      _query.clear();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _selecting = false;
        _error = 'Could not select match. $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _query,
                  textInputAction: TextInputAction.search,
                  enabled: !_searching && !_selecting,
                  onSubmitted: (_) => _search(),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Team, tournament, match ID, or CricHeroes URL',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _query.clear();
                              setState(() {
                                _results = const [];
                                _error = null;
                              });
                            },
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _searching || _selecting ? null : _search,
                child: _searching
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Search'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            selected == null
                ? 'Empty search lists live matches. Select one to use for live scoring.'
                : 'Scoring: ${selected.label ?? 'CricHeroes match ${selected.cricheroesMatchId}'}',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          if (_results.isNotEmpty) ...[
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _results.length,
                itemBuilder: (context, index) => _resultTile(_results[index]),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _resultTile(CricHeroesSearchMatch match) {
    final selected = widget.selected?.cricheroesMatchId == match.cricheroesMatchId;
    final details = [
      if (match.tournament != null) match.tournament,
      if (match.city != null) match.city,
      if (match.status != null) match.status,
      if (match.scoreLine != null) match.scoreLine,
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text('${match.team1} vs ${match.team2}'),
        subtitle: details.isEmpty ? null : Text(details),
        trailing: selected
            ? const Chip(label: Text('Selected'))
            : FilledButton(
                onPressed: _selecting ? null : () => _select(match),
                child: const Text('Use'),
              ),
      ),
    );
  }
}
