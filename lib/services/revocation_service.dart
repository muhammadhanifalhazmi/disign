import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RevocationService {
  final DatabaseReference _database = FirebaseDatabase.instance.ref();
  static const String _revocationRequestKey = 'revocation_request';

  // Submit revocation request
  Future<void> submitRevocationRequest({
    required String reason,
    required String description,
    String? supportingDocument,
  }) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw 'User not authenticated';
      }

      final requestId = _database.child('revocation_requests').push().key;
      if (requestId == null) {
        throw 'Failed to generate request ID';
      }

      final requestData = {
        'requestId': requestId,
        'userId': user.uid,
        'userEmail': user.email,
        'reason': reason,
        'description': description,
        'supportingDocument': supportingDocument,
        'status': 'pending',
        'requestedAt': DateTime.now().toIso8601String(),
        'processedAt': null,
        'processedBy': null,
        'adminNotes': null,
      };

      // Save to Firebase
      await _database.child('revocation_requests').child(requestId).set(requestData);

      // Save locally for user reference
      await _saveLocalRevocationRequest(requestData);

      // Update user profile
      await _database.child('users').child(user.uid).update({
        'revocationRequested': true,
        'revocationRequestId': requestId,
        'revocationRequestedAt': DateTime.now().toIso8601String(),
      });

    } catch (e) {
      throw 'Failed to submit revocation request: $e';
    }
  }

  // Save revocation request locally
  Future<void> _saveLocalRevocationRequest(Map<String, dynamic> requestData) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_revocationRequestKey, jsonEncode(requestData));
  }

  // Get local revocation request
  Future<Map<String, dynamic>?> getLocalRevocationRequest() async {
    final prefs = await SharedPreferences.getInstance();
    final requestJson = prefs.getString(_revocationRequestKey);
    
    if (requestJson != null) {
      return Map<String, dynamic>.from(jsonDecode(requestJson));
    }
    return null;
  }

  // Check if user has pending revocation request
  Future<bool> hasPendingRevocationRequest() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return false;

      final snapshot = await _database
          .child('revocation_requests')
          .orderByChild('userId')
          .equalTo(user.uid)
          .once();

      if (snapshot.snapshot.exists) {
        final requests = Map<String, dynamic>.from(snapshot.snapshot.value as Map);
        
        // Check if any request is still pending
        for (var request in requests.values) {
          if (request['status'] == 'pending') {
            return true;
          }
        }
      }
      
      return false;
    } catch (e) {
      return false;
    }
  }

  // Get revocation request status
  Future<Map<String, dynamic>?> getRevocationRequestStatus() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return null;

      final snapshot = await _database
          .child('revocation_requests')
          .orderByChild('userId')
          .equalTo(user.uid)
          .limitToLast(1)
          .once();

      if (snapshot.snapshot.exists) {
        final requests = Map<String, dynamic>.from(snapshot.snapshot.value as Map);
        final latestRequest = requests.values.first;
        return Map<String, dynamic>.from(latestRequest);
      }
      
      return null;
    } catch (e) {
      throw 'Failed to get revocation status: $e';
    }
  }

  // Cancel revocation request (if still pending)
  Future<void> cancelRevocationRequest(String requestId) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw 'User not authenticated';
      }

      // Update request status
      await _database.child('revocation_requests').child(requestId).update({
        'status': 'cancelled',
        'processedAt': DateTime.now().toIso8601String(),
        'adminNotes': 'Cancelled by user',
      });

      // Update user profile
      await _database.child('users').child(user.uid).update({
        'revocationRequested': false,
        'revocationRequestId': null,
      });

      // Remove local request
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_revocationRequestKey);

    } catch (e) {
      throw 'Failed to cancel revocation request: $e';
    }
  }

  // Get revocation reasons list
  List<String> getRevocationReasons() {
    return [
      'Key Compromise',
      'Certificate Authority Compromise',
      'Affiliation Changed',
      'Superseded',
      'Cessation of Operation',
      'Certificate Hold',
      'Remove from CRL',
      'Privilege Withdrawn',
      'AA Compromise',
      'Other',
    ];
  }

  // Clear local revocation data
  Future<void> clearLocalRevocationData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_revocationRequestKey);
  }
}
