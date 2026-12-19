import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/format.dart';
import '../../models/app_user.dart';
import '../../models/group.dart';
import '../activity/activity_service.dart';
import '../auth/user_service.dart';
import '../balances/balance_service.dart';

class GroupException implements Exception {
  final String message;

  const GroupException(this.message);

  @override
  String toString() => message;
}

class GroupService {
  final FirebaseFirestore? _firestoreOverride;
  final FirebaseAuth? _authOverride;
  final ActivityService? _activityServiceOverride;
  final BalanceService? _balanceServiceOverride;
  final UserService? _userServiceOverride;

  GroupService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    ActivityService? activityService,
    BalanceService? balanceService,
    UserService? userService,
  })  : _firestoreOverride = firestore,
        _authOverride = auth,
        _activityServiceOverride = activityService,
        _balanceServiceOverride = balanceService,
        _userServiceOverride = userService;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;
  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;
  ActivityService get _activityService =>
      _activityServiceOverride ?? ActivityService.instance;
  BalanceService get _balanceService =>
      _balanceServiceOverride ?? BalanceService.instance;
  UserService get _userService => _userServiceOverride ?? UserService.instance;

  static final GroupService instance = GroupService();

  static const int inviteCodeLength = 6;

  static const String inviteCodeAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

  static String generateInviteCode([Random? random]) {
    final rng = random ?? Random.secure();
    return List.generate(
      inviteCodeLength,
      (_) => inviteCodeAlphabet[rng.nextInt(inviteCodeAlphabet.length)],
    ).join();
  }

  static String normalizeInviteCode(String raw) {
    return raw.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
  }

  static bool isValidInviteCode(String code) {
    if (code.length != inviteCodeLength) return false;
    return code.split('').every(inviteCodeAlphabet.contains);
  }

  static const String inviteBaseUrl = 'https://app-group-expense.web.app/join';

  static String inviteLink(String code) => '$inviteBaseUrl/$code';

  static String inviteMessage(Group group) {
    return 'Bạn được mời vào nhóm "${group.name}"'
        '${inviteLink(group.inviteCode)}';
  }

  static String? validateGroupName(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Vui lòng nhập tên nhóm';
    if (text.length > 50) return 'Tên nhóm tối đa 50 ký tự';
    return null;
  }

  CollectionReference<Map<String, dynamic>> get _groupsRef =>
      _firestore.collection('groups');

  String get _currentUid {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw const GroupException('Bạn chưa đăng nhập.');
    return uid;
  }

  String get _currentName {
    final user = _auth.currentUser;
    final name = user?.displayName?.trim() ?? '';
    if (name.isNotEmpty) return name;
    return user?.email ?? 'Một thành viên';
  }

  Stream<List<Group>> watchUserGroups(String uid) {
    return _groupsRef.where('memberIds', arrayContains: uid).snapshots().map(
      (snap) {
        final groups =
            snap.docs.map((doc) => Group.fromMap(doc.id, doc.data())).toList();
        groups.sort((a, b) {
          final aTime = a.createdAt ?? DateTime.now();
          final bTime = b.createdAt ?? DateTime.now();
          return bTime.compareTo(aTime);
        });
        return groups;
      },
    );
  }

  Stream<Group?> watchGroup(String groupId) {
    return _groupsRef.doc(groupId).snapshots().map((snap) {
      final data = snap.data();
      return data == null ? null : Group.fromMap(snap.id, data);
    });
  }

  Future<Map<String, AppUser>> members(String groupId) async {
    final snap = await _groupsRef.doc(groupId).get();
    final data = snap.data();
    if (data == null) return {};
    return _userService.fetchUsers(Group.fromMap(snap.id, data).memberIds);
  }

  Future<Group> createGroup(String name) async {
    final uid = _currentUid;
    final trimmed = name.trim();
    final error = validateGroupName(trimmed);
    if (error != null) throw GroupException(error);

    final code = await _uniqueInviteCode();
    final docRef = await _groupsRef.add({
      'name': trimmed,
      'ownerId': uid,
      'memberIds': [uid],
      'inviteCode': code,
      'createdAt': FieldValue.serverTimestamp(),
    });

    await _activityService.log(
      docRef.id,
      'group_create',
      '$_currentName đã tạo nhóm $trimmed',
      docRef.id,
      uid,
    );

    return Group(
      id: docRef.id,
      name: trimmed,
      ownerId: uid,
      memberIds: [uid],
      inviteCode: code,
      createdAt: DateTime.now(),
    );
  }

  Future<String> _uniqueInviteCode() async {
    for (var attempt = 0; attempt < 5; attempt++) {
      final code = generateInviteCode();
      final existing =
          await _groupsRef.where('inviteCode', isEqualTo: code).limit(1).get();
      if (existing.docs.isEmpty) return code;
    }
    throw const GroupException('Không tạo được mã mời, vui lòng thử lại.');
  }

  Future<Group?> findByInviteCode(String rawCode) async {
    final code = normalizeInviteCode(rawCode);
    if (!isValidInviteCode(code)) {
      throw const GroupException('Mã mời gồm 6 ký tự chữ và số.');
    }
    final query =
        await _groupsRef.where('inviteCode', isEqualTo: code).limit(1).get();
    if (query.docs.isEmpty) return null;
    final doc = query.docs.first;
    return Group.fromMap(doc.id, doc.data());
  }

  Future<Group> joinByCode(String rawCode) async {
    final uid = _currentUid;
    final group = await findByInviteCode(rawCode);
    if (group == null) {
      throw const GroupException('Không tìm thấy nhóm với mã này.');
    }
    if (group.memberIds.contains(uid)) return group;

    await _groupsRef.doc(group.id).update({
      'memberIds': FieldValue.arrayUnion([uid]),
    });
    await _activityService.log(
      group.id,
      'member_join',
      '$_currentName đã tham gia nhóm',
      uid,
      uid,
    );

    return Group(
      id: group.id,
      name: group.name,
      ownerId: group.ownerId,
      memberIds: [...group.memberIds, uid],
      inviteCode: group.inviteCode,
      createdAt: group.createdAt,
    );
  }

  Future<void> renameGroup(String groupId, String newName) async {
    final uid = _currentUid;
    final trimmed = newName.trim();
    final error = validateGroupName(trimmed);
    if (error != null) throw GroupException(error);

    final group = await _getGroup(groupId);
    if (group.ownerId != uid) {
      throw const GroupException('Chỉ trưởng nhóm mới được đổi tên nhóm.');
    }
    await _groupsRef.doc(groupId).update({'name': trimmed});
    await _activityService.log(
      groupId,
      'group_rename',
      '$_currentName đã đổi tên nhóm thành $trimmed',
      groupId,
      uid,
    );
  }

  Future<bool> leaveGroup(String groupId) async {
    final uid = _currentUid;
    await _ensureSettled(groupId, uid, isSelf: true);

    final ref = _groupsRef.doc(groupId);
    final deleted = await _firestore.runTransaction<bool>((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data();
      if (data == null) return true;
      final group = Group.fromMap(snap.id, data);
      final remaining = group.memberIds.where((id) => id != uid).toList();
      if (remaining.isEmpty) {
        tx.delete(ref);
        return true;
      }
      tx.update(ref, {
        'memberIds': FieldValue.arrayRemove([uid]),
        if (group.ownerId == uid) 'ownerId': remaining.first,
      });
      return false;
    });

    if (!deleted) {
      await _activityService.log(
        groupId,
        'member_leave',
        '$_currentName đã rời nhóm',
        uid,
        uid,
      );
    }
    return deleted;
  }

  Future<void> removeMember(
    String groupId,
    String memberUid, {
    String? memberName,
  }) async {
    final uid = _currentUid;
    final group = await _getGroup(groupId);
    if (group.ownerId != uid) {
      throw const GroupException('Chỉ trưởng nhóm mới được xóa thành viên.');
    }
    if (memberUid == uid) {
      throw const GroupException('Hãy dùng "Rời nhóm" để tự rời khỏi nhóm.');
    }
    await _ensureSettled(groupId, memberUid, isSelf: false);

    await _groupsRef.doc(groupId).update({
      'memberIds': FieldValue.arrayRemove([memberUid]),
    });
    await _activityService.log(
      groupId,
      'member_remove',
      '$_currentName đã xóa ${memberName ?? 'một thành viên'} khỏi nhóm',
      memberUid,
      uid,
    );
  }

  Future<int> totalOwed(String uid) async {
    final snap =
        await _groupsRef.where('memberIds', arrayContains: uid).get();
    final nets = await Future.wait(
      snap.docs.map((doc) => _balanceService.netBalance(doc.id, uid)),
    );
    return nets.where((n) => n < 0).fold<int>(0, (total, n) => total - n);
  }

  Future<Group> _getGroup(String groupId) async {
    final snap = await _groupsRef.doc(groupId).get();
    final data = snap.data();
    if (data == null) throw const GroupException('Nhóm không còn tồn tại.');
    return Group.fromMap(snap.id, data);
  }

  Future<void> _ensureSettled(
    String groupId,
    String uid, {
    required bool isSelf,
  }) async {
    final net = await _balanceService.netBalance(groupId, uid);
    if (net == 0) return;
    final who = isSelf ? 'Bạn' : 'Thành viên này';
    final state = net < 0 ? 'còn nợ' : 'còn được nhận';
    throw GroupException(
      '$who $state ${formatVnd(net.abs())}. '
      'Cần thanh toán hết trước khi rời nhóm.',
    );
  }
}
