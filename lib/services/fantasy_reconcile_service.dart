import '../models/fantasy_scoring_rules.dart';
import '../models/live_score.dart';
import '../models/tournament.dart';
import 'fantasy_engine.dart';
import 'fantasy_scoring_service.dart';
import 'fantasy_service.dart';
import 'predictor_engine.dart';

class FantasyReconcileService {
  FantasyReconcileService({
    FantasyService? fantasy,
    FantasyScoringService? scoring,
  })  : _fantasy = fantasy ?? FantasyService(),
        _scoring = scoring ?? FantasyScoringService();

  final FantasyService _fantasy;
  final FantasyScoringService _scoring;

  Future<int> reconcileMatch({
    required String matchId,
    required LiveScore score,
    FantasyScoringRules? rules,
  }) async {
    if (score.status != 'completed' && !score.isComplete) {
      return 0;
    }
    final resolved = rules ?? await _scoring.loadRules();
    final entries = await _fantasy.fetchEntries(matchId);
    final scores = <FantasyMatchScore>[];
    for (final entry in entries) {
      final result = FantasyEngine.score(score, entry, rules: resolved);
      scores.add(FantasyMatchScore(
        userId: entry.userId,
        userName: entry.userName,
        matchId: matchId,
        total: result.total,
        byPlayer: {
          for (final player in entry.players)
            player.name: result.byPlayer[player.name]?.points ?? 0,
        },
      ));
    }
    await _fantasy.saveReconciledScores(
      matchId: matchId,
      liveMatchId: score.matchId,
      rules: resolved.toMap(),
      scores: scores,
    );
    return scores.length;
  }

  Future<int> reconcileCompleted({
    required List<MatchInfo> fixtures,
    required Map<String, LiveScore> scores,
    FantasyScoringRules? rules,
  }) async {
    final resolved = rules ?? await _scoring.loadRules();
    final linked = PredictorEngine.linkedScores(
      matches: fixtures,
      scores: scores,
    );
    var reconciled = 0;
    for (final fixture in fixtures) {
      final score = linked[fixture.id] ?? scores[fixture.id];
      if (score == null) continue;
      if (score.status != 'completed' && !score.isComplete) continue;
      await _fantasy.saveMatchMeta(
        matchId: fixture.id,
        team1: score.team1,
        team2: score.team2,
        date: fixture.date,
        time: fixture.time,
        liveMatchId: score.matchId,
      );
      reconciled += await reconcileMatch(
        matchId: fixture.id,
        score: score,
        rules: resolved,
      );
    }
    return reconciled;
  }
}
