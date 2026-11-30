import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../features/auth/data/user_repository.dart';
import '../../data/models/project_model.dart';
import '../../data/repositories/project_repository.dart';
import '../project_controller.dart';

class ProjectSettingsScreen extends ConsumerStatefulWidget {
  final ProjectModel project;

  const ProjectSettingsScreen({super.key, required this.project});

  @override
  ConsumerState<ProjectSettingsScreen> createState() => _ProjectSettingsScreenState();
}

class _ProjectSettingsScreenState extends ConsumerState<ProjectSettingsScreen> {
  String _initialChar(String value) {
    final trimmed = value.trim();
    return trimmed.isNotEmpty ? trimmed[0].toUpperCase() : '?';
  }

  String _roleLabel(String role) {
    switch (role) {
      case 'owner':
        return 'Trưởng dự án (Owner)';
      case 'admin':
        return 'Quản trị viên (Admin)';
      default:
        return 'Thành viên (Member)';
    }
  }

  Color _roleColor(String role, ColorScheme colorScheme) {
    switch (role) {
      case 'owner':
        return Colors.orange;
      case 'admin':
        return colorScheme.primary;
      default:
        return colorScheme.onSurfaceVariant;
    }
  }

  void _showAddMemberSheet(List<String> currentMemberIds) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return Consumer(
          builder: (sheetContext, ref, _) {
            final usersAsync = ref.watch(allUsersStreamProvider);
            return Container(
              height: MediaQuery.of(sheetContext).size.height * 0.7,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Thêm đồng đội',
                    style: GoogleFonts.nunito(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const Gap(16),
                  Expanded(
                    child: usersAsync.when(
                      loading: () => const Center(child: CircularProgressIndicator()),
                      error: (e, st) => const Center(child: Text('Lỗi tải danh sách')),
                      data: (users) {
                        final availableUsers = users
                            .where((u) => !currentMemberIds.contains(u['uid']))
                            .toList();
                        if (availableUsers.isEmpty) {
                          return const Center(
                            child: Text('Tất cả mọi người đều đã tham gia dự án!'),
                          );
                        }

                        return ListView.builder(
                          itemCount: availableUsers.length,
                          itemBuilder: (itemContext, index) {
                            final user = availableUsers[index];
                            final uid = (user['uid'] ?? '').toString();
                            final name = (user['name'] ?? 'Ẩn danh').toString();
                            final avatar = (user['avatar'] ?? '').toString();

                            return ListTile(
                              leading: CircleAvatar(
                                backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
                                child: avatar.isEmpty ? Text(_initialChar(name)) : null,
                              ),
                              title: Text(name, style: GoogleFonts.nunito(fontWeight: FontWeight.bold)),
                              trailing: ElevatedButton(
                                style: ElevatedButton.styleFrom(shape: const StadiumBorder()),
                                child: const Text('Thêm'),
                                onPressed: () async {
                                  Navigator.pop(sheetContext);
                                  await ref
                                      .read(projectRepositoryProvider)
                                      .addMemberToProject(widget.project.id, uid);
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Đã thêm $name vào dự án!')),
                                  );
                                },
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showEditProjectDialog(ProjectModel project) async {
    final nameController = TextEditingController(text: project.name);
    final descController = TextEditingController(text: project.description);

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Chỉnh sửa dự án', style: GoogleFonts.nunito(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'Tên dự án'),
            ),
            const Gap(12),
            TextField(
              controller: descController,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Mô tả'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('HỦY')),
          ElevatedButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('LƯU')),
        ],
      ),
    );

    final newName = nameController.text.trim();
    final newDesc = descController.text.trim();
    nameController.dispose();
    descController.dispose();

    if (saved == true && newName.isNotEmpty) {
      await ref.read(projectRepositoryProvider).updateProject(project.id, {
        'name': newName,
        'description': newDesc,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã cập nhật thông tin dự án!')),
        );
      }
    }
  }

  Future<void> _confirmDeleteProject(ProjectModel project) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa dự án?'),
        content: Text(
          'Toàn bộ công việc trong dự án "${project.name}" cũng sẽ bị xóa vĩnh viễn. Bạn có chắc chắn?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('HỦY')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('XÓA DỰ ÁN', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(projectRepositoryProvider).deleteProject(project.id);
      if (!mounted) return;
      context.go('/home');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã xóa dự án "${project.name}"')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
    final projectAsync = ref.watch(projectStreamProvider(widget.project.id));
    final allUsersAsync = ref.watch(allUsersStreamProvider);

    final fallbackColor = ProjectModel.parseColor(widget.project.colorHex);
    final activeProject = projectAsync.valueOrNull;
    final projectColor =
        activeProject != null ? ProjectModel.parseColor(activeProject.colorHex) : fallbackColor;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: projectColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Cài đặt Dự án',
          style: GoogleFonts.nunito(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        actions: [
          if (activeProject != null && activeProject.isAdminOrOwner(currentUserId))
            IconButton(
              icon: const Icon(Icons.edit_rounded, color: Colors.white),
              tooltip: 'Sửa thông tin dự án',
              onPressed: () => _showEditProjectDialog(activeProject),
            ),
        ],
      ),
      body: projectAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => Center(child: Text('Lỗi tải thông tin dự án: $e')),
        data: (project) {
          if (project == null) {
            return const Center(child: Text('Dự án không tồn tại hoặc đã bị xóa'));
          }

          final isOwner = project.isOwner(currentUserId);
          final isAdminOrOwner = project.isAdminOrOwner(currentUserId);

          return SingleChildScrollView(
            child: Column(
              children: [
                // 1. INFO HEADER
                Container(
                  width: double.infinity,
                  color: projectColor,
                  padding: const EdgeInsets.only(bottom: 30, top: 10),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 40,
                        backgroundColor: Colors.white,
                        child: Icon(Icons.dashboard_rounded, size: 40, color: projectColor),
                      ),
                      const Gap(16),
                      Text(
                        project.name,
                        style: GoogleFonts.nunito(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      if (project.description.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                          child: Text(
                            project.description,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.nunito(color: Colors.white70),
                          ),
                        ),
                    ],
                  ),
                ),
                const Gap(24),

                // 2. THÀNH VIÊN & PHÂN QUYỀN RBAC
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${project.memberIds.length} Thành viên',
                        style: GoogleFonts.nunito(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 16,
                        ),
                      ),
                      if (isAdminOrOwner)
                        TextButton.icon(
                          onPressed: () => _showAddMemberSheet(project.memberIds),
                          icon: const Icon(Icons.person_add_rounded, size: 20),
                          label: Text(
                            'Thêm người',
                            style: GoogleFonts.nunito(fontWeight: FontWeight.bold),
                          ),
                        ),
                    ],
                  ),
                ),

                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: colorScheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: allUsersAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(20),
                      child: CircularProgressIndicator(),
                    ),
                    error: (e, st) => const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Lỗi tải danh sách'),
                    ),
                    data: (users) {
                      final projectMembers =
                          users.where((u) => project.memberIds.contains(u['uid'])).toList();

                      return Column(
                        children: projectMembers.map((user) {
                          final uid = (user['uid'] ?? '').toString();
                          final memberName = (user['name'] ?? 'Ẩn danh').toString();
                          final memberAvatar = (user['avatar'] ?? '').toString();
                          final role = project.roleOf(uid);
                          final isMe = uid == currentUserId;
                          final isTargetOwner = project.isOwner(uid);
                          final canKick = !isMe &&
                              !isTargetOwner &&
                              (isOwner || (isAdminOrOwner && role == 'member'));

                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: colorScheme.primary.withValues(alpha: 0.2),
                              backgroundImage:
                                  memberAvatar.isNotEmpty ? NetworkImage(memberAvatar) : null,
                              child: memberAvatar.isEmpty ? Text(_initialChar(memberName)) : null,
                            ),
                            title: Text(
                              isMe ? '$memberName (Bạn)' : memberName,
                              style: GoogleFonts.nunito(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                              _roleLabel(role),
                              style: GoogleFonts.nunito(
                                color: _roleColor(role, colorScheme),
                                fontSize: 12,
                                fontWeight: role != 'member' ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (isOwner && !isMe && !isTargetOwner)
                                  PopupMenuButton<String>(
                                    tooltip: 'Phân quyền',
                                    icon: Icon(
                                      Icons.admin_panel_settings_outlined,
                                      color: colorScheme.primary,
                                    ),
                                    onSelected: (newRole) async {
                                      await ref
                                          .read(projectRepositoryProvider)
                                          .updateMemberRole(project.id, uid, newRole);
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Đã đổi quyền của $memberName thành ${_roleLabel(newRole)}',
                                          ),
                                        ),
                                      );
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                        value: 'admin',
                                        child: Text('Quản trị viên (Admin)'),
                                      ),
                                      PopupMenuItem(
                                        value: 'member',
                                        child: Text('Thành viên (Member)'),
                                      ),
                                    ],
                                  ),
                                if (canKick)
                                  IconButton(
                                    icon: const Icon(
                                      Icons.person_remove_rounded,
                                      color: Colors.redAccent,
                                    ),
                                    onPressed: () async {
                                      await ref
                                          .read(projectRepositoryProvider)
                                          .removeMemberFromProject(project.id, uid);
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('Đã xóa $memberName khỏi dự án'),
                                        ),
                                      );
                                    },
                                  ),
                              ],
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),
                ),

                // 3. NÚT XÓA DỰ ÁN (CHỈ OWNER — ĐẶC TẢ 3.1)
                if (isOwner) ...[
                  const Gap(32),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 20),
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _confirmDeleteProject(project),
                      icon: const Icon(Icons.delete_forever_rounded, color: Colors.redAccent),
                      label: Text(
                        'XÓA DỰ ÁN NÀY',
                        style: GoogleFonts.nunito(
                          color: Colors.redAccent,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        side: const BorderSide(color: Colors.redAccent),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                  ),
                ],
                const Gap(40),
              ],
            ),
          );
        },
      ),
    );
  }
}
