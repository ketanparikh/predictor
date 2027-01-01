import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/fantasy.dart';

class FantasyMatchScore {
  final String userId;
  final String userName;
  final String matchId;
  final double total;
  final Map<String, double> byPlayer;

  const FantasyMatchScore({
    required this.userId,
    required this.userName,
    required this.matchId,
    required this.total,
    this.byPlayer = const {},
  });

  factory FantasyMatchScore.fromMap(String matchId, Map<String, dynamic> map) {
    final raw = map['byPlayer'];
    final byPlayer = <String, double>{};
    if (raw is Map) {
      raw.forEach((key, value) {
        if (value is num) byPlayer['$key'] = value.toDouble();
      });
    }
    return FantasyMatchScore(
      userId: map['userId'] as String? ?? '',
      userName: map['userName'] as String? ?? 'Player',
      matchId: map['matchId'] as String? ?? matchId,
      total: (map['total'] as num?)?.toDouble() ?? 0,
      byPlayer: byPlayer,
    );
  }
}

class FantasyService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _entries(String matchId) =>
      _db.collection('fantasy').doc(matchId).collection('entries');

  CollectionReference<Map<String, dynamic>> _scores(String matchId) =>
      _db.collection('fantasy').doc(matchId).collection('scores');

  Map<String, dynamic> _normalize(Map<String, dynamic> data) {
    final copy = Map<String, dynamic>.from(data);
    final submitted = copy['submittedAt'];
    if (submitted is Timestamp) {
      copy['submittedAt'] = submitted.toDate().toIso8601String();
    }
    return copy;
  }

  Stream<List<FantasyEntry>> watchEntries(String matchId) {
    return _entries(matchId).snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => FantasyEntry.fromMap(matchId, {
                ..._normalize(doc.data()),
                'userId': doc.id,
              }))
          .toList();
    });
  }

  Stream<FantasyEntry?> watchEntry(String matchId, String userId) {
    return _entries(matchId).doc(userId).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      return FantasyEntry.fromMap(matchId, {
        ..._normalize(doc.data()!),
        'userId': doc.id,
      });
    });
  }

  Future<List<FantasyEntry>> fetchEntries(String matchId) async {
    final snapshot = await _entries(matchId).get();
    return snapshot.docs
        .map((doc) => FantasyEntry.fromMap(matchId, {
              ..._normalize(doc.data()),
              'userId': doc.id,
            }))
        .toList();
  }

  Future<List<FantasyMatchScore>> fetchScores(String matchId) async {
    final snapshot = await _scores(matchId).get();
    return snapshot.docs
        .map((doc) => FantasyMatchScore.fromMap(matchId, {
              ...doc.data(),
              'userId': doc.id,
            }))
        .toList();
  }

  Stream<FantasyMatchScore?> watchScore(String matchId, String userId) {
    return _scores(matchId).doc(userId).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      return FantasyMatchScore.fromMap(matchId, {
        ...doc.data()!,
        'userId': doc.id,
      });
    });
  }

  Stream<List<FantasyMatchScore>> watchScores(String matchId) {
    return _scores(matchId).snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => FantasyMatchScore.fromMap(matchId, {
                ...doc.data(),
                'userId': doc.id,
              }))
          .toList();
    });
  }

  Future<void> saveEntry(
    FantasyEntry entry, {
    String? team1,
    String? team2,
    String? date,
    String? time,
    String? liveMatchId,
  }) async {
    try {
      await _db.collection('fantasy').doc(entry.matchId).set({
        'matchId': entry.matchId,
        if (team1 != null) 'team1': team1,
        if (team2 != null) 'team2': team2,
        if (date != null) 'date': date,
        if (time != null) 'time': time,
        if (liveMatchId != null) 'liveMatchId': liveMatchId,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
    await _entries(entry.matchId).doc(entry.userId).set({
      ...entry.toMap(),
      'submittedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> saveMatchMeta({
    required String matchId,
    required String team1,
    required String team2,
    String? date,
    String? time,
    String? liveMatchId,
  }) async {
    await _db.collection('fantasy').doc(matchId).set({
      'matchId': matchId,
      'team1': team1,
      'team2': team2,
      if (date != null) 'date': date,
      if (time != null) 'time': time,
      if (liveMatchId != null) 'liveMatchId': liveMatchId,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> saveReconciledScores({
    required String matchId,
    required String liveMatchId,
    required Map<String, dynamic> rules,
    required List<FantasyMatchScore> scores,
  }) async {
    final batch = _db.batch();
    final matchRef = _db.collection('fantasy').doc(matchId);
    batch.set(
      matchRef,
      {
        'matchId': matchId,
        'liveMatchId': liveMatchId,
        'reconciled': true,
        'rules': rules,
        'reconciledAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    for (final score in scores) {
      batch.set(_scores(matchId).doc(score.userId), {
        'userId': score.userId,
        'userName': score.userName,
        'matchId': matchId,
        'total': score.total,
        'byPlayer': score.byPlayer,
        'reconciledAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }
}
