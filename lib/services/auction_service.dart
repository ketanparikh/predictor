import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import '../models/team.dart';
import '../utils/auction_live_mapper.dart';
import '../utils/jcpl_team_names.dart';

class AuctionService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'auctions';
  final String _category = 'mens';

  DocumentReference<Map<String, dynamic>> _liveDoc(String id) =>
      _firestore.collection('auctionLive').doc(id);

  CollectionReference<Map<String, dynamic>> get _legacyTeams =>
      _firestore.collection(_collection).doc(_category).collection('teams');

  // Get all teams for the men's auction. Other screens still use this.
  Future<List<Team>> getTeams() async {
    try {
      final mapped = await _readCategory('mens');
      if (mapped.isNotEmpty) return mapped;

      final snapshot = await _legacyTeams.get();
      if (snapshot.docs.isEmpty) {
        await _initializeTeams();
        return AuctionLiveMapper.placeholders();
      }
      return _teamsFromLegacy(snapshot);
    } catch (e) {
      print('Error getting teams: $e');
      return AuctionLiveMapper.placeholders();
    }
  }

  // Stream teams for real-time updates from the live auction
  Stream<List<Team>> getTeamsStream() => watchCategory('mens');

  /// One-shot roster for a schedule category.
  Future<List<Team>> getCategoryTeams(String category) async {
    try {
      switch (category) {
        case 'womens':
          return _readCategory('womens');
        case 'boys':
          final snapshot = await _liveDoc('kids').get();
          return _withJadeSyndicateAddition(
            AuctionLiveMapper.fromFirestoreData(
              snapshot.data(),
              audience: AuctionRosterAudience.boys,
            ),
          );
        case 'girls':
          return _girlsTeams();
        default:
          return getTeams();
      }
    } catch (_) {
      return const [];
    }
  }

  /// Live franchise roster for a Teams-tab category.
  /// The kids auction is boys only. Girls use the registered squads.
  Stream<List<Team>> watchCategory(String category) {
    switch (category) {
      case 'womens':
        return _watchDoc('womens', requireAllotted: true);
      case 'boys':
        return _watchDoc(
          'kids',
          audience: AuctionRosterAudience.boys,
          requireAllotted: true,
        ).map(_withJadeSyndicateAddition);
      case 'girls':
        return Stream.fromFuture(_girlsTeams());
      default:
        return _watchMens();
    }
  }

  Future<List<Team>> _girlsTeams() async {
    try {
      final raw = await rootBundle.loadString('assets/config/teams.json');
      final data = json.decode(raw) as Map<String, dynamic>;
      final teams = <Team>[];
      for (final item in data['girlsTeams'] as List? ?? const []) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        final name = '${map['name'] ?? ''}'.trim();
        if (name.isEmpty) continue;
        teams.add(Team(
          id: '${map['id'] ?? ''}'.trim(),
          name: name,
          captain: '${map['captain'] ?? ''}'.trim().isEmpty
              ? null
              : '${map['captain']}'.trim(),
          viceCaptain: '${map['viceCaptain'] ?? ''}'.trim().isEmpty
              ? null
              : '${map['viceCaptain']}'.trim(),
          players: ((map['players'] as List?) ?? const [])
              .map((player) => '$player'.trim())
              .where((player) => player.isNotEmpty)
              .toList(),
        ));
      }
      return teams;
    } catch (e) {
      print('Error loading girls teams: $e');
      return const <Team>[];
    }
  }

  /// Reyansh Jadhao was added to Jade Syndicate after the kids auction.
  List<Team> _withJadeSyndicateAddition(List<Team> teams) {
    const player = 'Reyansh Jadhao';
    return [
      for (final team in teams)
        if (JcplTeamNames.same(team.name, 'Jade Syndicate') &&
            !team.players.any(
              (name) => name.trim().toLowerCase() == player.toLowerCase(),
            ))
          team.copyWith(players: [...team.players, player])
        else
          team,
    ];
  }

  Stream<List<Team>> _watchDoc(
    String id, {
    AuctionRosterAudience? audience,
    bool requireAllotted = false,
  }) {
    return _liveDoc(id).snapshots().map((snapshot) {
      final data = snapshot.data();
      if (requireAllotted &&
          !AuctionLiveMapper.hasAllottedPlayers(data, audience: audience)) {
        return const <Team>[];
      }
      return AuctionLiveMapper.fromFirestoreData(data, audience: audience);
    });
  }

  Stream<List<Team>> _watchMens() {
    return Stream.multi((controller) {
      Map<String, dynamic>? mens;
      Map<String, dynamic>? current;
      var mensReady = false;
      var currentReady = false;

      void emit() {
        if (!mensReady || !currentReady) return;
        final fromMens = AuctionLiveMapper.fromFirestoreData(mens);
        if (fromMens.isNotEmpty) {
          controller.add(fromMens);
          return;
        }
        final fromCurrent = AuctionLiveMapper.fromFirestoreData(current);
        controller.add(
          fromCurrent.isNotEmpty ? fromCurrent : AuctionLiveMapper.placeholders(),
        );
      }

      final mensSub = _liveDoc('mens').snapshots().listen((snapshot) {
        mens = snapshot.data();
        mensReady = true;
        emit();
      }, onError: controller.addError);
      final currentSub = _liveDoc('current').snapshots().listen((snapshot) {
        current = snapshot.data();
        currentReady = true;
        emit();
      }, onError: controller.addError);
      controller.onCancel = () {
        mensSub.cancel();
        currentSub.cancel();
      };
    });
  }

  Future<List<Team>> _readCategory(String category) async {
    if (category == 'mens') {
      final mens = AuctionLiveMapper.fromFirestoreData(
        (await _liveDoc('mens').get()).data(),
      );
      if (mens.isNotEmpty) return mens;
      return AuctionLiveMapper.fromFirestoreData(
        (await _liveDoc('current').get()).data(),
      );
    }
    return AuctionLiveMapper.fromFirestoreData(
      (await _liveDoc(category).get()).data(),
    );
  }

  List<Team> _teamsFromLegacy(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final teams = snapshot.docs.map((doc) {
      final data = doc.data();
      return Team.fromMap({...data, 'id': doc.id});
    }).toList();

    teams.sort((a, b) {
      final aNum = int.tryParse(a.id.replaceAll('team_', '')) ?? 0;
      final bNum = int.tryParse(b.id.replaceAll('team_', '')) ?? 0;
      return aNum.compareTo(bNum);
    });
    return teams;
  }

  // Initialize 12 teams
  Future<void> _initializeTeams() async {
    try {
      final batch = _firestore.batch();
      for (int i = 1; i <= 12; i++) {
        final teamRef = _legacyTeams.doc('team_$i');
        batch.set(teamRef, {
          'id': 'team_$i',
          'name': 'Team $i',
          'players': <String>[],
        });
      }
      await batch.commit();
      print('Initialized 12 teams for auctions');
    } catch (e) {
      print('Error initializing teams: $e');
    }
  }

  // Assign player to team
  Future<void> assignPlayerToTeam(String teamId, String playerName) async {
    try {
      final teamRef = _legacyTeams.doc(teamId);

      // Get current team data
      final teamDoc = await teamRef.get();
      if (!teamDoc.exists) {
        throw Exception('Team not found');
      }

      final currentData = teamDoc.data()!;
      final currentPlayers = List<String>.from(currentData['players'] ?? []);

      // Check if player is already in another team
      await _removePlayerFromAllTeams(playerName);

      // Add player to this team
      if (!currentPlayers.contains(playerName)) {
        currentPlayers.add(playerName);
        await teamRef.update({'players': currentPlayers});
        print('Assigned $playerName to team $teamId');
      }
    } catch (e) {
      print('Error assigning player to team: $e');
      rethrow;
    }
  }

  // Remove player from all teams (before assigning to new team)
  Future<void> _removePlayerFromAllTeams(String playerName) async {
    try {
      final teamsSnapshot = await _legacyTeams.get();

      final batch = _firestore.batch();
      for (final teamDoc in teamsSnapshot.docs) {
        final currentPlayers = List<String>.from(teamDoc.data()['players'] ?? []);
        if (currentPlayers.contains(playerName)) {
          currentPlayers.remove(playerName);
          batch.update(teamDoc.reference, {'players': currentPlayers});
        }
      }
      await batch.commit();
    } catch (e) {
      print('Error removing player from teams: $e');
    }
  }

  // Remove player from a specific team
  Future<void> removePlayerFromTeam(String teamId, String playerName) async {
    try {
      final teamRef = _legacyTeams.doc(teamId);

      final teamDoc = await teamRef.get();
      if (!teamDoc.exists) {
        throw Exception('Team not found');
      }

      final currentData = teamDoc.data()!;
      final currentPlayers = List<String>.from(currentData['players'] ?? []);
      currentPlayers.remove(playerName);

      await teamRef.update({'players': currentPlayers});
      print('Removed $playerName from team $teamId');
    } catch (e) {
      print('Error removing player from team: $e');
      rethrow;
    }
  }
}
