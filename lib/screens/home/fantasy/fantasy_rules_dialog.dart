import 'package:flutter/material.dart';

import '../../../models/fantasy_scoring_rules.dart';
import '../../../theme/app_theme.dart';

Future<void> showFantasyRulesDialog(
  BuildContext context,
  FantasyScoringRules rules,
) {
  String n(double value) =>
      value == value.roundToDouble() ? value.toStringAsFixed(0) : '$value';

  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: AppTheme.backgroundColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Fantasy League rules',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _rule('Squad',
                'Pick 8 players from either side. Maximum 4 players from one team.'),
            _rule('Captain',
                'Choose a captain and vice-captain. Captain scores ${n(rules.captainMultiplier)}x, vice-captain ${n(rules.viceCaptainMultiplier)}x.'),
            _rule('Lock',
                'You can edit a submitted team until the first ball of the match. After that the team is locked.'),
            _rule('Batting',
                'Each run +${n(rules.run)}, so a four is +${n(rules.run * 4)} and a six is +${n(rules.run * 6)}. 10/20/30/50 runs add +${n(rules.milestone10)}/+${n(rules.milestone20)}/+${n(rules.milestone30)}/+${n(rules.milestone50)}. A duck is ${n(rules.duck)}.'),
            _rule('Bowling',
                'Dot ball +${n(rules.dotBall)}, wicket +${n(rules.wicket)}, 2/3/4/5 wickets +${n(rules.wicket2)}/+${n(rules.wicket3)}/+${n(rules.wicket4)}/+${n(rules.wicket5)}, maiden +${n(rules.maiden)}.'),
            _rule('Fielding',
                'Catch +${n(rules.catchPoints)}, 3 catches +${n(rules.catch3Bonus)}, stumping +${n(rules.stumping)}, run out +${n(rules.runOut)}.'),
            _rule('Leaderboard',
                'Points follow the Live scorecard and add up across every Fantasy match.'),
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

Widget _rule(String title, String body) {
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
