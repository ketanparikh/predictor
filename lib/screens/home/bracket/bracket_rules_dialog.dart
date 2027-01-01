import 'package:flutter/material.dart';

import '../../../services/bracket_engine.dart';
import '../../../theme/app_theme.dart';

Future<void> showBracketRulesDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: AppTheme.backgroundColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Bracket Challenge rules',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      content: const SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Rule(
              'Picks',
              'Open a category and pick the winner of every league match. Semi-finalists and finalists then fill automatically from those group picks. After that, pick the knockout winners through to the champion.',
            ),
            _Rule(
              'Scoring',
              'Each correct winner earns +${BracketEngine.correctPoints} points. Each wrong winner is ${BracketEngine.wrongPoints} points.',
            ),
            _Rule(
              'Lock',
              'A match pick locks after the first ball of that match on the Live tab. You can change unlocked picks until then.',
            ),
            _Rule(
              'Leaderboard',
              'Totals from Men\'s, Women\'s, Boys, and Girls all count on the Bracket leaderboard.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Got it'),
        ),
      ],
    ),
  );
}

class _Rule extends StatelessWidget {
  final String title;
  final String body;

  const _Rule(this.title, this.body);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(body),
        ],
      ),
    );
  }
}
