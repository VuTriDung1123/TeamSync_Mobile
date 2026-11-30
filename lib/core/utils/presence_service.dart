import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

class PresenceService extends WidgetsBindingObserver {
  static final PresenceService _instance = PresenceService._internal();

  factory PresenceService() => _instance;

  PresenceService._internal();

  bool _initialized = false;
  StreamSubscription<User?>? _authSub;

  void init() {
    if (_initialized) return;
    _initialized = true;
    WidgetsBinding.instance.addObserver(this);

    // Lắng nghe thay đổi đăng nhập để cập nhật online ngay khi user login
    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        _updateStatus(true, uid: user.uid);
      }
    });

    // Cập nhật trạng thái thành online khi khởi tạo (nếu đã đăng nhập)
    _updateStatus(true);
  }

  void dispose() {
    if (!_initialized) return;
    _initialized = false;
    WidgetsBinding.instance.removeObserver(this);
    _authSub?.cancel();
    _authSub = null;
    _updateStatus(false);
  }

  /// Gọi trước khi FirebaseAuth.signOut() để đánh dấu offline ngay lập tức
  Future<void> setOffline() async {
    await _updateStatus(false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    if (state == AppLifecycleState.resumed) {
      _updateStatus(true);
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _updateStatus(false);
    }
  }

  Future<void> _updateStatus(bool isOnline, {String? uid}) async {
    final targetUid = uid ?? FirebaseAuth.instance.currentUser?.uid;
    if (targetUid == null) return;

    try {
      await FirebaseFirestore.instance.collection('users').doc(targetUid).set({
        'isOnline': isOnline,
        'lastSeen': FieldValue.serverTimestamp(),
        'lastActive': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error updating presence: $e');
    }
  }
}
