import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/project_model.dart';

final projectRepositoryProvider = Provider<ProjectRepository>((ref) {
  return ProjectRepository(FirebaseFirestore.instance);
});

class ProjectRepository {
  final FirebaseFirestore _firestore;

  ProjectRepository(this._firestore);

  Future<void> createProject(ProjectModel project) async {
    await _firestore.collection('projects').add(project.toMap());
  }

  Stream<List<ProjectModel>> getUserProjects(String uid) {
    if (uid.isEmpty) return Stream.value([]);

    return _firestore
        .collection('projects')
        .where('memberIds', arrayContains: uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => ProjectModel.fromMap(doc.data(), doc.id))
          .toList();
    });
  }

  Stream<ProjectModel?> getProjectStream(String projectId) {
    return _firestore.collection('projects').doc(projectId).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      return ProjectModel.fromMap(doc.data()!, doc.id);
    });
  }

  Future<ProjectModel?> getProjectById(String projectId) async {
    final doc = await _firestore.collection('projects').doc(projectId).get();
    if (!doc.exists || doc.data() == null) return null;
    return ProjectModel.fromMap(doc.data()!, doc.id);
  }

  Future<void> updateProject(String projectId, Map<String, dynamic> data) async {
    await _firestore.collection('projects').doc(projectId).update(data);
  }

  /// Xóa dự án kèm toàn bộ công việc (tasks) thuộc dự án đó
  Future<void> deleteProject(String projectId) async {
    final tasksSnapshot = await _firestore
        .collection('tasks')
        .where('projectId', isEqualTo: projectId)
        .get();

    const batchLimit = 400;
    final docs = tasksSnapshot.docs;
    for (int i = 0; i < docs.length; i += batchLimit) {
      final batch = _firestore.batch();
      final end = (i + batchLimit < docs.length) ? i + batchLimit : docs.length;
      for (int j = i; j < end; j++) {
        batch.delete(docs[j].reference);
      }
      await batch.commit();
    }

    await _firestore.collection('projects').doc(projectId).delete();
  }

  Future<void> addMemberToProject(String projectId, String userId) async {
    await _firestore.collection('projects').doc(projectId).update({
      'memberIds': FieldValue.arrayUnion([userId]),
      'roles.$userId': 'member',
    });
  }

  Future<void> removeMemberFromProject(String projectId, String userId) async {
    await _firestore.collection('projects').doc(projectId).update({
      'memberIds': FieldValue.arrayRemove([userId]),
      'roles.$userId': FieldValue.delete(),
    });
  }

  Future<void> updateMemberRole(String projectId, String userId, String role) async {
    await _firestore.collection('projects').doc(projectId).update({
      'roles.$userId': role,
    });
  }
}
