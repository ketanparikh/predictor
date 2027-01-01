import 'dart:async';

import '../models/live_score.dart';
import 'cricheroes_live_service.dart';
import 'live_score_service.dart';

/// Live scorecard snapshots used by Fantasy scoring.
///
/// Firestore `liveScores` updates as in-app scoring saves each ball. CricHeroes
/// matches are also polled here so Fantasy keeps moving when the Live tab is
/// not open to write those scorecards.
class LiveScorecardFeed {
  LiveScorecardFeed({
    LiveScoreService? scores,
    CricHeroesLiveService? cricheroes,
  })  : _scores = scores ?? LiveScoreService(),
        _cricheroes = cricheroes ?? CricHeroesLiveService();

  final LiveScoreService _scores;
  final CricHeroesLiveService _cricheroes;

  Stream<Map<String, LiveScore>> watch() {
    late final StreamController<Map<String, LiveScore>> controller;
    StreamSubscription<Map<String, LiveScore>>? scoreSub;
    StreamSubscription<CricHeroesLiveConfig>? configSub;
    final feedSubs = <int, StreamSubscription<LiveScore>>{};
    var firestore = <String, LiveScore>{};
    final polled = <String, LiveScore>{};
    var config = CricHeroesLiveConfig.empty;

    void emit() {
      if (controller.isClosed) return;
      controller.add({...firestore, ...polled});
    }

    Future<void> stopPoller(int matchId) async {
      await feedSubs.remove(matchId)?.cancel();
      polled.remove('ch-$matchId');
    }

    void syncPollers() {
      final wanted = <int>{};
      if (config.enabled) {
        for (final match in config.matches) {
          wanted.add(match.cricheroesMatchId);
        }
      }
      for (final id in feedSubs.keys.toList()) {
        if (!wanted.contains(id)) {
          unawaited(stopPoller(id));
        }
      }
      for (final id in wanted) {
        if (feedSubs.containsKey(id)) continue;
        feedSubs[id] = _cricheroes
            .watchMatch(id, interval: config.pollInterval)
            .listen((score) {
          polled[score.matchId] = score;
          emit();
        }, onError: (_) {});
      }
      emit();
    }

    controller = StreamController<Map<String, LiveScore>>(
      onListen: () {
        scoreSub = _scores.watchScores().listen((scores) {
          firestore = scores;
          emit();
        }, onError: controller.addError);
        configSub = _cricheroes.watchConfig().listen((next) {
          config = next;
          syncPollers();
        }, onError: (_) {
          syncPollers();
        });
      },
      onCancel: () async {
        await scoreSub?.cancel();
        await configSub?.cancel();
        for (final id in feedSubs.keys.toList()) {
          await stopPoller(id);
        }
      },
    );
    return controller.stream;
  }
}
