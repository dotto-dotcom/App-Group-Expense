import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/app_user.dart';

class UserService {
  final FirebaseFirestore? _firestoreOverride;
  final FirebaseAuth? _authOverride;

  UserService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestoreOverride = firestore,
        _authOverride = auth;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;
  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;

  static final UserService instance = UserService();

  DocumentReference<Map<String, dynamic>> _userRef(String uid) {
    return _firestore.collection('users').doc(uid);
  }

  Stream<AppUser?> watchUser(String uid) {
    return _userRef(uid).snapshots().map((snap) {
      final data = snap.data();
      return data == null ? null : AppUser.fromMap(snap.id, data);
    });
  }

  Future<Map<String, AppUser>> fetchUsers(List<String> uids) async {
    final result = <String, AppUser>{};
    for (var i = 0; i < uids.length; i += 30) {
      final chunk = uids.sublist(i, i + 30 > uids.length ? uids.length : i + 30);
      final snap = await _firestore
          .collection('users')
          .where(FieldPath.documentId, whereIn: chunk)
          .get();
      for (final doc in snap.docs) {
        result[doc.id] = AppUser.fromMap(doc.id, doc.data());
      }
    }
    return {
      for (final uid in uids)
        if (result[uid] != null) uid: result[uid]!,
    };
  }

  Future<void> updateProfile({
    required String displayName,
    String? avatarBase64,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Chưa đăng nhập');

    final name = displayName.trim();
    await user.updateDisplayName(name);
    await _userRef(user.uid).set({
      'displayName': name,
      'email': user.email ?? '',
      if (avatarBase64 != null)
        'avatarBase64': avatarBase64.isEmpty ? FieldValue.delete() : avatarBase64,
    }, SetOptions(merge: true));
  }
}
