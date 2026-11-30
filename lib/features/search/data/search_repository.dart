import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../chat/domain/models/message_model.dart';
import '../../projects/data/models/task_model.dart';

class MessageSearchResult {
  final Message message;
  final String roomId;
  final bool isGroup;
  final String targetId;
  final String roomTitle;
  final String roomAvatar;

  const MessageSearchResult({
    required this.message,
    required this.roomId,
    required this.isGroup,
    required this.targetId,
    required this.roomTitle,
    required this.roomAvatar,
  });
}

final searchRepositoryProvider = Provider((ref) => SearchRepository());

class SearchRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<List<TaskModel>> searchTasks(String query) async {
    final user = _auth.currentUser;
    final trimmed = query.trim().toLowerCase();
    if (user == null || trimmed.isEmpty) return [];

    final projectsSnapshot = await _firestore
        .collection('projects')
        .where('memberIds', arrayContains: user.uid)
        .get();

    final List<TaskModel> allTasks = [];

    for (final project in projectsSnapshot.docs) {
      final tasksSnapshot = await _firestore
          .collection('tasks')
          .where('projectId', isEqualTo: project.id)
          .limit(100)
          .get();

      for (final doc in tasksSnapshot.docs) {
        final task = TaskModel.fromMap(doc.data(), doc.id);
        if (task.title.toLowerCase().contains(trimmed) ||
            task.description.toLowerCase().contains(trimmed)) {
          allTasks.add(task);
        }
      }
    }

    return allTasks;
  }

  Future<List<MessageSearchResult>> searchMessages(String query) async {
    final user = _auth.currentUser;
    final trimmed = query.trim().toLowerCase();
    if (user == null || trimmed.isEmpty) return [];

    final chatRoomsSnapshot = await _firestore
        .collection('chat_rooms')
        .where('users', arrayContains: user.uid)
        .get();

    final usersSnapshot = await _firestore.collection('users').get();
    final Map<String, Map<String, dynamic>> usersById = {
      for (final doc in usersSnapshot.docs) doc.id: doc.data(),
    };

    final List<MessageSearchResult> results = [];

    for (final room in chatRoomsSnapshot.docs) {
      final roomData = room.data();
      final isGroup = roomData['isGroup'] == true;

      String targetId;
      String roomTitle;
      String roomAvatar;

      if (isGroup) {
        targetId = (roomData['roomId'] ?? room.id).toString();
        roomTitle = (roomData['groupName'] ?? 'Nhóm').toString();
        roomAvatar = (roomData['groupAvatar'] ?? '').toString();
      } else {
        final members = List<String>.from(roomData['users'] ?? []);
        targetId = members.firstWhere((id) => id != user.uid, orElse: () => '');
        final other = usersById[targetId] ?? const {};
        roomTitle = (other['name'] ?? 'Người dùng').toString();
        roomAvatar = (other['avatar'] ?? '').toString();
      }

      // Giới hạn 50 tin nhắn gần nhất mỗi phòng để đảm bảo hiệu năng NFR
      final messagesSnapshot = await _firestore
          .collection('chat_rooms')
          .doc(room.id)
          .collection('messages')
          .orderBy('createdAt', descending: true)
          .limit(50)
          .get();

      for (final doc in messagesSnapshot.docs) {
        final msg = Message.fromMap(doc.data(), doc.id);
        if (msg.type == MessageType.text &&
            !msg.isDeleted &&
            msg.text.toLowerCase().contains(trimmed)) {
          results.add(
            MessageSearchResult(
              message: msg,
              roomId: room.id,
              isGroup: isGroup,
              targetId: targetId,
              roomTitle: roomTitle,
              roomAvatar: roomAvatar,
            ),
          );
        }
      }
    }

    results.sort((a, b) => b.message.createdAt.compareTo(a.message.createdAt));
    return results;
  }
}

final globalSearchTasksProvider =
    FutureProvider.autoDispose.family<List<TaskModel>, String>((ref, query) {
  return ref.read(searchRepositoryProvider).searchTasks(query);
});

final globalSearchMessagesProvider =
    FutureProvider.autoDispose.family<List<MessageSearchResult>, String>((ref, query) {
  return ref.read(searchRepositoryProvider).searchMessages(query);
});
