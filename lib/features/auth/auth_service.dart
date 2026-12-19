import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseFirestore? _firestoreOverride;
  final FirebaseAuth? _authOverride;

  AuthService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestoreOverride = firestore,
        _authOverride = auth;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;
  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;

  static final AuthService instance = AuthService();

  User? get currentUser => _auth.currentUser;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  Future<void> register({
    required String displayName,
    required String email,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user!;
    final name = displayName.trim();
    await user.updateDisplayName(name);
    await _firestore.collection('users').doc(user.uid).set({
      'displayName': name,
      'email': user.email ?? email.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await _ensureUserDoc(credential.user!);
  }

  Future<void> sendPasswordReset(String email) {
    return _auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> logout() => _auth.signOut();

  Future<void> _ensureUserDoc(User user) async {
    final ref = _firestore.collection('users').doc(user.uid);
    final snap = await ref.get();
    if (snap.exists) return;
    final email = user.email ?? '';
    await ref.set({
      'displayName': user.displayName ?? email.split('@').first,
      'email': email,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}

String authErrorMessage(Object error) {
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'invalid-email':
        return 'Email không hợp lệ.';
      case 'user-disabled':
        return 'Tài khoản đã bị khóa.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email hoặc mật khẩu không đúng.';
      case 'email-already-in-use':
        return 'Email này đã được đăng ký.';
      case 'weak-password':
        return 'Mật khẩu quá yếu (tối thiểu 6 ký tự).';
      case 'too-many-requests':
        return 'Thử quá nhiều lần, vui lòng đợi một lúc rồi thử lại.';
      case 'network-request-failed':
        return 'Không có kết nối mạng.';
      default:
        return error.message ?? 'Lỗi xác thực (${error.code}).';
    }
  }
  return 'Đã xảy ra lỗi: $error';
}

class AuthValidators {
  AuthValidators._();

  static final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  static String? email(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Vui lòng nhập email';
    if (!_emailPattern.hasMatch(text)) return 'Email không hợp lệ';
    return null;
  }

  static String? password(String? value) {
    if ((value ?? '').length < 6) return 'Mật khẩu tối thiểu 6 ký tự';
    return null;
  }

  static String? displayName(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Vui lòng nhập tên hiển thị';
    if (text.length > 40) return 'Tên tối đa 40 ký tự';
    return null;
  }
}
