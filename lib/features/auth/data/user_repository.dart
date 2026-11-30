import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../presentation/auth_controller.dart';

/// Danh sách TOÀN BỘ user (bao gồm cả chính mình) để hiển thị thành viên nhóm / dự án / gán task
final allUsersStreamProvider = StreamProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  final authState = ref.watch(authStateChangesProvider);
  final currentUser = authState.valueOrNull;

  if (currentUser == null) {
    return Stream.value([]);
  }

  return FirebaseFirestore.instance.collection('users').snapshots().map((snapshot) {
    return snapshot.docs.map((doc) {
      final data = Map<String, dynamic>.from(doc.data());
      data['uid'] = data['uid'] ?? doc.id;
      return data;
    }).toList();
  });
});

/// Danh sách tất cả user KHÁC (loại trừ chính mình) cho tìm đồng đội / tạo nhóm mới
final usersStreamProvider = StreamProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  final authState = ref.watch(authStateChangesProvider);
  final currentUser = authState.valueOrNull;

  if (currentUser == null) {
    return Stream.value([]);
  }

  return FirebaseFirestore.instance.collection('users').snapshots().map((snapshot) {
    return snapshot.docs
        .map((doc) {
          final data = Map<String, dynamic>.from(doc.data());
          data['uid'] = data['uid'] ?? doc.id;
          return data;
        })
        .where((data) => data['uid'] != currentUser.uid)
        .toList();
  });
});

/// Lắng nghe hồ sơ realtime của chính mình từ Firestore
final currentUserProfileProvider = StreamProvider.autoDispose<Map<String, dynamic>?>((ref) {
  final authState = ref.watch(authStateChangesProvider);
  final user = authState.valueOrNull;
  if (user == null) return Stream.value(null);

  return FirebaseFirestore.instance
      .collection('users')
      .doc(user.uid)
      .snapshots()
      .map((doc) => doc.data());
});
