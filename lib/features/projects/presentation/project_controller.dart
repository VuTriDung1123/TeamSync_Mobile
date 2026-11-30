import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_controller.dart';
import '../data/models/project_model.dart';
import '../data/models/task_model.dart';
import '../data/repositories/project_repository.dart';
import '../data/repositories/task_repository.dart';

/// Danh sách dự án realtime của user hiện tại
final userProjectsProvider = StreamProvider.autoDispose<List<ProjectModel>>((ref) {
  final uid = ref.watch(authStateChangesProvider).valueOrNull?.uid ?? '';
  if (uid.isEmpty) return Stream.value([]);
  return ref.watch(projectRepositoryProvider).getUserProjects(uid);
});

/// Lắng nghe realtime chi tiết 1 dự án (tên, màu, thành viên, phân quyền)
final projectStreamProvider = StreamProvider.autoDispose.family<ProjectModel?, String>((ref, projectId) {
  return ref.watch(projectRepositoryProvider).getProjectStream(projectId);
});

/// Danh sách Task realtime theo Project ID
final projectTasksProvider = StreamProvider.autoDispose.family<List<TaskModel>, String>((ref, projectId) {
  return ref.watch(taskRepositoryProvider).getProjectTasks(projectId);
});

/// Danh sách công việc đang được giao cho user hiện tại (chưa hoàn thành)
final myActiveTasksProvider = StreamProvider.autoDispose<List<TaskModel>>((ref) {
  final uid = ref.watch(authStateChangesProvider).valueOrNull?.uid ?? '';
  if (uid.isEmpty) return Stream.value([]);

  return FirebaseFirestore.instance
      .collection('tasks')
      .where('assigneeIds', arrayContains: uid)
      .snapshots()
      .map((snapshot) {
    final tasks = snapshot.docs
        .map((doc) => TaskModel.fromMap(doc.data(), doc.id))
        .where((task) => task.status != TaskStatus.done)
        .toList();
    tasks.sort((a, b) {
      if (a.deadline != null && b.deadline != null) {
        return a.deadline!.compareTo(b.deadline!);
      }
      if (a.deadline != null) return -1;
      if (b.deadline != null) return 1;
      return b.createdAt.compareTo(a.createdAt);
    });
    return tasks;
  });
});
