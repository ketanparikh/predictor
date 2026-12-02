import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/admin_emails.dart';

class AdminProvider with ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  bool _isAdmin = false;
  bool _loading = true;

  bool get isAdmin => _isAdmin;
  bool get loading => _loading;

  AdminProvider() {
    final currentUser = _auth.currentUser;
    if (currentUser != null) {
      _checkAdmin(currentUser);
    } else {
      _loading = false;
      notifyListeners();
    }

    _auth.authStateChanges().listen((user) async {
      if (user == null) {
        _isAdmin = false;
        _loading = false;
        notifyListeners();
      } else {
        await _checkAdmin(user);
      }
    });
  }

  Future<void> _checkAdmin(User user) async {
    try {
      _loading = true;
      notifyListeners();

      final byEmail = AdminEmails.isAdminEmail(user.email);
      if (byEmail) {
        _isAdmin = true;
        // Keep admins/{uid} in sync so Firestore rules and tools that key by uid work.
        try {
          await _db.collection('admins').doc(user.uid).set({
            'email': user.email?.trim().toLowerCase(),
            'displayName': user.displayName,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        } catch (_) {}
        return;
      }

      final snap = await _db.collection('admins').doc(user.uid).get();
      _isAdmin = snap.exists;
    } catch (e) {
      _isAdmin = AdminEmails.isAdminEmail(user.email);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }
}
