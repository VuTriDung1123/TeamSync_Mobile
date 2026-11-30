import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class ProjectModel {
  final String id;
  final String name;
  final String description;
  final String colorHex;
  final List<String> memberIds;
  final Map<String, dynamic> roles; // Phân quyền {uid: 'owner' | 'admin' | 'member'}
  final DateTime createdAt;
  final String createdBy;

  ProjectModel({
    required this.id,
    required this.name,
    this.description = '',
    this.colorHex = '#FFB7B2',
    this.memberIds = const [],
    this.roles = const {},
    required this.createdAt,
    required this.createdBy,
  });

  String roleOf(String uid) {
    final role = roles[uid]?.toString();
    if (role != null && role.isNotEmpty) return role;
    if (createdBy == uid && uid.isNotEmpty) return 'owner';
    return 'member';
  }

  bool isOwner(String uid) => uid.isNotEmpty && (roleOf(uid) == 'owner' || createdBy == uid);

  bool isAdminOrOwner(String uid) => isOwner(uid) || roleOf(uid) == 'admin';

  static Color parseColor(String hex, {Color fallback = const Color(0xFFFFB7B2)}) {
    try {
      final cleaned = hex.trim().replaceFirst('#', '');
      if (cleaned.length == 6) {
        return Color(int.parse('0xFF$cleaned'));
      } else if (cleaned.length == 8) {
        return Color(int.parse('0x$cleaned'));
      }
      return fallback;
    } catch (_) {
      return fallback;
    }
  }

  factory ProjectModel.fromMap(Map<String, dynamic> map, String id) {
    return ProjectModel(
      id: id,
      name: (map['name'] ?? '').toString(),
      description: (map['description'] ?? '').toString(),
      colorHex: (map['colorHex'] ?? '#FFB7B2').toString(),
      memberIds: List<String>.from(map['memberIds'] ?? []),
      roles: Map<String, dynamic>.from(map['roles'] ?? {}),
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdBy: (map['createdBy'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'description': description,
      'colorHex': colorHex,
      'memberIds': memberIds,
      'roles': roles,
      'createdAt': Timestamp.fromDate(createdAt),
      'createdBy': createdBy,
    };
  }
}
