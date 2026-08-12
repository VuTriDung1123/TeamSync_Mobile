import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../projects/data/models/task_model.dart';
import '../../chat/domain/models/message_model.dart';

final searchRepositoryProvider = Provider((ref) => SearchRepository());

class SearchRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<List<TaskModel>> searchTasks(String query) async {
    final user = _auth.currentUser;
    if (user == null || query.trim().isEmpty) return [];

    // Tìm kiếm trong các dự án mà người dùng tham gia
    final projectsSnapshot = await _firestore.collection('projects')
        .where('memberIds', arrayContains: user.uid)
        .get();
        
    List<TaskModel> allTasks = [];
    
    for (var project in projectsSnapshot.docs) {
      final tasksSnapshot = await _firestore.collection('tasks')
          .where('projectId', isEqualTo: project.id)
          .get();
          
      for (var doc in tasksSnapshot.docs) {
        final task = TaskModel.fromMap(doc.data(), doc.id);
        // Lọc text thủ công vì Firestore không hỗ trợ full-text search
        if (task.title.toLowerCase().contains(query.toLowerCase()) || 
            task.description.toLowerCase().contains(query.toLowerCase())) {
          allTasks.add(task);
        }
      }
    }
    
    return allTasks;
  }

  Future<List<Message>> searchMessages(String query) async {
    final user = _auth.currentUser;
    if (user == null || query.trim().isEmpty) return [];

    final chatRoomsSnapshot = await _firestore.collection('chat_rooms')
        .where('users', arrayContains: user.uid)
        .get();

    List<Message> allMessages = [];

    for (var room in chatRoomsSnapshot.docs) {
      final messagesSnapshot = await _firestore.collection('chat_rooms')
          .doc(room.id)
          .collection('messages')
          .where('type', isEqualTo: 'text')
          .get();
          
      for (var doc in messagesSnapshot.docs) {
        final msg = Message.fromMap(doc.data(), doc.id);
        if (msg.text.toLowerCase().contains(query.toLowerCase())) {
          allMessages.add(msg);
        }
      }
    }
    
    // Sort by created at
    allMessages.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return allMessages;
  }
}

final globalSearchTasksProvider = FutureProvider.family<List<TaskModel>, String>((ref, query) {
  return ref.read(searchRepositoryProvider).searchTasks(query);
});

final globalSearchMessagesProvider = FutureProvider.family<List<Message>, String>((ref, query) {
  return ref.read(searchRepositoryProvider).searchMessages(query);
});
