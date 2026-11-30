import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/utils/presence_service.dart';
import '../../../core/utils/push_notification_service.dart';
import '../../../core/utils/secure_storage_service.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    firebaseAuth: FirebaseAuth.instance,
    googleSignIn: GoogleSignIn(),
    secureStorage: ref.read(secureStorageProvider),
    firestore: FirebaseFirestore.instance,
  );
});

class AuthRepository {
  final FirebaseAuth _firebaseAuth;
  final GoogleSignIn _googleSignIn;
  final SecureStorageService _secureStorage;
  final FirebaseFirestore _firestore;

  AuthRepository({
    required FirebaseAuth firebaseAuth,
    required GoogleSignIn googleSignIn,
    required SecureStorageService secureStorage,
    required FirebaseFirestore firestore,
  })  : _firebaseAuth = firebaseAuth,
        _googleSignIn = googleSignIn,
        _secureStorage = secureStorage,
        _firestore = firestore;

  Stream<User?> get authStateChanges => _firebaseAuth.authStateChanges();

  Future<void> _saveTokenLocally(User? user) async {
    if (user != null) {
      final token = await user.getIdToken();
      if (token != null) {
        await _secureStorage.saveToken(token);
      }
    }
  }

  /// Đồng bộ hồ sơ người dùng lên Firestore mà không ghi đè tên/avatar đã tùy chỉnh
  Future<void> _syncUserDocument(User? user, {String? initialName}) async {
    if (user == null) return;
    try {
      final docRef = _firestore.collection('users').doc(user.uid);
      final snapshot = await docRef.get();
      if (!snapshot.exists) {
        final fallbackName = (initialName != null && initialName.isNotEmpty)
            ? initialName
            : (user.displayName?.isNotEmpty == true
                ? user.displayName!
                : (user.email?.split('@').first ?? 'Thành viên mới'));
        await docRef.set({
          'uid': user.uid,
          'email': user.email ?? '',
          'name': fallbackName,
          'avatar': user.photoURL ?? '',
          'createdAt': FieldValue.serverTimestamp(),
          'isOnline': true,
          'lastSeen': FieldValue.serverTimestamp(),
          'lastActive': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } else {
        await docRef.set({
          'uid': user.uid,
          'email': user.email ?? '',
          'isOnline': true,
          'lastSeen': FieldValue.serverTimestamp(),
          'lastActive': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint('Error syncing user document: $e');
    }
  }

  Future<UserCredential> signInWithEmail(String email, String password) async {
    final credential = await _firebaseAuth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    await _saveTokenLocally(credential.user);
    await _syncUserDocument(credential.user);
    return credential;
  }

  Future<UserCredential> signUpWithEmail(String name, String email, String password) async {
    final credential = await _firebaseAuth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    await credential.user?.updateDisplayName(name);
    await credential.user?.reload();
    final updatedUser = _firebaseAuth.currentUser ?? credential.user;
    await _saveTokenLocally(updatedUser);
    await _syncUserDocument(updatedUser, initialName: name);
    return credential;
  }

  Future<UserCredential?> signInWithGoogle() async {
    final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
    if (googleUser == null) return null;

    final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
    final AuthCredential credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    final userCredential = await _firebaseAuth.signInWithCredential(credential);
    await _saveTokenLocally(userCredential.user);
    await _syncUserDocument(userCredential.user);
    return userCredential;
  }

  Future<UserCredential> signInWithGitHub() async {
    final GithubAuthProvider githubProvider = GithubAuthProvider();
    final userCredential = await _firebaseAuth.signInWithProvider(githubProvider);
    await _saveTokenLocally(userCredential.user);
    await _syncUserDocument(userCredential.user);
    return userCredential;
  }

  Future<void> sendPasswordResetEmail(String email) async {
    await _firebaseAuth.sendPasswordResetEmail(email: email);
  }

  Future<void> signOut() async {
    await PresenceService().setOffline();
    await PushNotificationService().clearFcmToken();
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    await _firebaseAuth.signOut();
    await _secureStorage.deleteToken();
  }
}
