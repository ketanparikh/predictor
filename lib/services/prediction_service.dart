import 'package:cloud_firestore/cloud_firestore.dart';

class PredictionService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> saveUserPrediction({
    required String userId,
    required String userName,
    required String tournamentId,
    required String matchId,
    required Map<String, String> answers,
    required DateTime submittedAt,
    List<String> questionIds = const [],
    String? category,
  }) async {
    // Store predictions under tournament/match for backend aggregation
    final predictionDoc = _db
        .collection('tournaments')
        .doc(tournamentId)
        .collection('matches')
        .doc(matchId)
        .collection('predictions')
        .doc(userId);

    try {
      // Debug log for troubleshooting
      // ignore: avoid_print
      print('Saving prediction userId=$userId tId=$tournamentId mId=$matchId answers=${answers.length}');

      await predictionDoc.set({
        'userId': userId,
        'userName': userName,
        'tournamentId': tournamentId,
        'matchId': matchId,
        'answers': answers,
        'questionIds': questionIds,
        if (category != null) 'category': category,
        'submittedAt': Timestamp.fromDate(submittedAt),
      }, SetOptions(merge: true));
    } catch (e) {
      // ignore: avoid_print
      print('Failed to save prediction: $e');
      rethrow;
    }
  }

  Future<Map<String, String>?> loadUserPrediction({
    required String tournamentId,
    required String matchId,
    required String userId,
  }) async {
    final snap = await _db
        .collection('tournaments')
        .doc(tournamentId)
        .collection('matches')
        .doc(matchId)
        .collection('predictions')
        .doc(userId)
        .get();
    if (!snap.exists) return null;
    final raw = snap.data()?['answers'];
    if (raw is! Map) return null;
    return {
      for (final entry in raw.entries) '${entry.key}': '${entry.value}',
    };
  }

  Future<Map<String, String>?> loadOutcome({
    required String tournamentId,
    required String matchId,
  }) async {
    final snap = await _db
        .collection('tournaments')
        .doc(tournamentId)
        .collection('matches')
        .doc(matchId)
        .collection('meta')
        .doc('outcome')
        .get();
    final raw = snap.data()?['correctAnswers'];
    if (raw is! Map) return null;
    return {
      for (final entry in raw.entries) '${entry.key}': '${entry.value}',
    };
  }
}


