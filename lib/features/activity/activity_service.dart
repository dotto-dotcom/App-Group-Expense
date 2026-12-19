import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/activity.dart';

/// Manages `groups/{groupId}/activity/{id}` records (C7).
class ActivityService {
  final FirebaseFirestore? _firestoreOverride;
  final FirebaseAuth? _authOverride;

  ActivityService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestoreOverride = firestore,
        _authOverride = auth;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;
  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;

  static final ActivityService instance = ActivityService();

  CollectionReference<Map<String, dynamic>> _activityRef(String groupId) {
    return _firestore.collection('groups').doc(groupId).collection('activity');
  }

  /// Writes an activity entry to `groups/{groupId}/activity`.
  ///
  /// Example:
  /// `ActivityService.instance.log(groupId, 'expense_add', 'Huy đã thêm Ăn trưa 300.000 đ', expenseId);`
  Future<void> log(
    String groupId,
    String type,
    String text, [
    String? refId,
    String? actorUid,
  ]) async {
    final uid = actorUid ?? _auth.currentUser?.uid ?? '';
    await _activityRef(groupId).add({
      'type': type,
      'actorUid': uid,
      'text': text,
      'refId': ?refId,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Streams the latest [limit] (default 50) activity records for a group.
  Stream<List<Activity>> watchActivities(String groupId, {int limit = 50}) {
    return _activityRef(groupId)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => Activity.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }
}
