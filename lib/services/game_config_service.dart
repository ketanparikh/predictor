import 'package:cloud_firestore/cloud_firestore.dart';

/// Stores admin-controlled game configuration such as which days are playable.
class GameConfigService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'config';
  final String _docId = 'game_control';

  /// Returns the set of tournament (day) ids that are currently enabled.
  Future<Set<String>> fetchPlayableTournamentIds() async {
    try {
      final doc =
          await _firestore.collection(_collection).doc(_docId).get();
      if (!doc.exists) return <String>{};
      final data = doc.data() ?? {};
      final list = (data['playableTournamentIds'] as List?)
              ?.whereType<String>()
              .toList() ??
          <String>[];
      return list.toSet();
    } catch (e) {
      // ignore: avoid_print
      print('Error fetching playableTournamentIds: $e');
      return <String>{};
    }
  }

  /// Persists the set of playable tournament (day) ids configured by admin.
  Future<void> savePlayableTournamentIds(Set<String> ids) async {
    try {
      print('[GameConfigService] Saving playable tournament IDs: $ids');
      await _firestore.collection(_collection).doc(_docId).set(
        {
          'playableTournamentIds': ids.toList(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      print('[GameConfigService] Successfully saved playable tournament IDs');
    } catch (e) {
      print('Error saving playableTournamentIds: $e');
      rethrow; // Re-throw so caller knows save failed
    }
  }

  /// Whether the JCPL schedule is visible to everyone.
  /// Missing or unreadable config stays unpublished.
  Future<bool> fetchSchedulePublished() async {
    try {
      final doc = await _firestore.collection(_collection).doc(_docId).get();
      return doc.data()?['schedulePublished'] == true;
    } catch (e) {
      print('Error fetching schedulePublished: $e');
      return false;
    }
  }

  Stream<bool> watchSchedulePublished() {
    return _firestore.collection(_collection).doc(_docId).snapshots().map(
          (doc) => doc.data()?['schedulePublished'] == true,
        );
  }

  Future<void> setSchedulePublished(bool published) async {
    await _firestore.collection(_collection).doc(_docId).set(
      {
        'schedulePublished': published,
        'scheduleUpdatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }
}


