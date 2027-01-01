import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/fantasy_scoring_rules.dart';

class FantasyScoringService {
  FantasyScoringService({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> get _doc =>
      _db.collection('config').doc('fantasyScoring');

  Stream<FantasyScoringRules> watchRules() {
    return _doc.snapshots().map((snap) {
      return FantasyScoringRules.fromMap(snap.data());
    });
  }

  Future<FantasyScoringRules> loadRules() async {
    final snap = await _doc.get();
    return FantasyScoringRules.fromMap(snap.data());
  }

  Future<void> saveRules(FantasyScoringRules rules) async {
    await _doc.set({
      ...rules.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
