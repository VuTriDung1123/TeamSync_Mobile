import 'package:cloud_firestore/cloud_firestore.dart';

enum TaskStatus { todo, inProgress, review, done }
enum TaskPriority { low, medium, high }

class ChecklistItem {
  String id;
  String title;
  bool isDone;

  ChecklistItem({required this.id, required this.title, this.isDone = false});

  ChecklistItem copy() => ChecklistItem(id: id, title: title, isDone: isDone);

  factory ChecklistItem.fromMap(Map<String, dynamic> map) {
    return ChecklistItem(
      id: (map['id'] ?? '').toString(),
      title: (map['title'] ?? '').toString(),
      isDone: map['isDone'] == true,
    );
  }

  Map<String, dynamic> toMap() {
    return {'id': id, 'title': title, 'isDone': isDone};
  }
}

class TaskModel {
  final String id;
  final String projectId;
  final String title;
  final String description;
  final TaskStatus status;
  final TaskPriority priority;
  final List<String> assigneeIds;
  final List<String> tags;
  final List<ChecklistItem> checklist;
  final DateTime? deadline;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String createdBy;

  TaskModel({
    required this.id,
    required this.projectId,
    required this.title,
    this.description = '',
    this.status = TaskStatus.todo,
    this.priority = TaskPriority.medium,
    this.assigneeIds = const [],
    this.tags = const [],
    this.checklist = const [],
    this.deadline,
    required this.createdAt,
    required this.updatedAt,
    required this.createdBy,
  });

  factory TaskModel.fromMap(Map<String, dynamic> map, String id) {
    return TaskModel(
      id: id,
      projectId: (map['projectId'] ?? '').toString(),
      title: (map['title'] ?? '').toString(),
      description: (map['description'] ?? '').toString(),
      status: TaskStatus.values.firstWhere(
        (e) => e.name == (map['status'] ?? 'todo'),
        orElse: () => TaskStatus.todo,
      ),
      priority: TaskPriority.values.firstWhere(
        (e) => e.name == (map['priority'] ?? 'medium'),
        orElse: () => TaskPriority.medium,
      ),
      assigneeIds: List<String>.from(map['assigneeIds'] ?? []),
      tags: List<String>.from(map['tags'] ?? []),
      checklist: (map['checklist'] as List<dynamic>?)
              ?.map((item) => ChecklistItem.fromMap(Map<String, dynamic>.from(item)))
              .toList() ??
          [],
      deadline: (map['deadline'] as Timestamp?)?.toDate(),
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdBy: (map['createdBy'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'projectId': projectId,
      'title': title,
      'description': description,
      'status': status.name,
      'priority': priority.name,
      'assigneeIds': assigneeIds,
      'tags': tags,
      'checklist': checklist.map((item) => item.toMap()).toList(),
      'deadline': deadline != null ? Timestamp.fromDate(deadline!) : null,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'createdBy': createdBy,
    };
  }
}
