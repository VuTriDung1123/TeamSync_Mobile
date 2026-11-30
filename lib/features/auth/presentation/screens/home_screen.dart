import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../chat/data/chat_repository.dart';
import '../../../chat/presentation/screens/chat_screen.dart';
import '../../../chat/presentation/screens/create_group_sheet.dart';
import '../../../projects/data/models/project_model.dart';
import '../../../projects/data/models/task_model.dart';
import '../../../projects/data/repositories/project_repository.dart';
import '../../../projects/presentation/project_controller.dart';
import '../../../projects/presentation/widgets/create_project_sheet.dart';
import '../../../projects/presentation/widgets/create_task_sheet.dart';
import '../../data/user_repository.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _openTaskDetail(BuildContext context, WidgetRef ref, TaskModel task) async {
    final projects = ref.read(userProjectsProvider).valueOrNull ?? [];
    ProjectModel? project = projects.where((p) => p.id == task.projectId).firstOrNull;
    project ??= await ref.read(projectRepositoryProvider).getProjectById(task.projectId);

    if (!context.mounted) return;
    if (project == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không tìm thấy dự án của công việc này!')),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => CreateTaskSheet(project: project!, taskId: task.id),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(
            'TeamSync',
            style: GoogleFonts.nunito(
              color: colorScheme.primary,
              fontWeight: FontWeight.w900,
              fontSize: 26,
              letterSpacing: 1.2,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Tạo dự án mới',
              icon: Icon(Icons.add_box_rounded, color: colorScheme.onSurface),
              onPressed: () {
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  builder: (context) => const CreateProjectSheet(),
                );
              },
            ),
            IconButton(
              tooltip: 'Tìm đồng đội',
              icon: Icon(Icons.person_add_alt_1_rounded, color: colorScheme.onSurface),
              onPressed: () => context.push('/search'),
            ),
            IconButton(
              tooltip: 'Tìm kiếm toàn cục',
              icon: Icon(Icons.search_rounded, color: colorScheme.onSurface),
              onPressed: () => context.push('/global-search'),
            ),
            IconButton(
              tooltip: 'Cài đặt hồ sơ',
              icon: CircleAvatar(
                radius: 16,
                backgroundColor: colorScheme.primary.withValues(alpha: 0.2),
                child: Icon(Icons.settings_rounded, size: 18, color: colorScheme.onSurface),
              ),
              onPressed: () => context.push('/settings'),
            ),
            IconButton(
              tooltip: 'Tạo nhóm chat',
              icon: Icon(Icons.group_add_rounded, color: colorScheme.onSurface),
              onPressed: () {
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (context) => const CreateGroupSheet(),
                );
              },
            ),
            const Gap(8),
          ],
          bottom: TabBar(
            labelColor: colorScheme.primary,
            unselectedLabelColor: colorScheme.onSurfaceVariant,
            indicatorColor: colorScheme.primary,
            labelStyle: GoogleFonts.nunito(fontWeight: FontWeight.bold, fontSize: 16),
            tabs: const [
              Tab(text: 'Việc của tôi'),
              Tab(text: 'Dự án'),
              Tab(text: 'Đồng đội'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildMyTasksTab(context, ref, colorScheme),
            _buildProjectsTab(context, ref, colorScheme),
            _buildTeamTab(context, ref, colorScheme),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // TAB 1: QUẢN LÝ DỰ ÁN
  // ==========================================
  Widget _buildProjectsTab(BuildContext context, WidgetRef ref, ColorScheme colorScheme) {
    final projectsAsync = ref.watch(userProjectsProvider);

    return projectsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, stack) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline_rounded, color: Colors.red, size: 48),
              const Gap(16),
              Text(
                'Lỗi tải dự án.\nVui lòng kiểm tra Firebase Database Rules hoặc Index!',
                textAlign: TextAlign.center,
                style: GoogleFonts.nunito(color: Colors.red.shade700, fontSize: 16),
              ),
              const Gap(8),
              Text(
                err.toString(),
                style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 11),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
      data: (projects) {
        if (projects.isEmpty) {
          return Center(
            child: Text(
              'Chưa có dự án nào.\nBấm icon [+] góc trên để tạo mới nhé! 🌸',
              textAlign: TextAlign.center,
              style: GoogleFonts.nunito(color: colorScheme.onSurfaceVariant, fontSize: 16),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: projects.length,
          itemBuilder: (context, index) {
            final project = projects[index];
            final projectColor = ProjectModel.parseColor(project.colorHex);

            return Card(
              margin: const EdgeInsets.only(bottom: 16),
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              color: colorScheme.surface,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => context.push('/project-detail', extra: project),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: projectColor.withValues(alpha: 0.35), width: 2),
                  ),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(color: projectColor, shape: BoxShape.circle),
                          ),
                          const Gap(12),
                          Expanded(
                            child: Text(
                              project.name,
                              style: GoogleFonts.nunito(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, color: colorScheme.onSurfaceVariant),
                        ],
                      ),
                      if (project.description.isNotEmpty) ...[
                        const Gap(8),
                        Text(
                          project.description,
                          style: GoogleFonts.nunito(color: colorScheme.onSurfaceVariant),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const Gap(16),
                      Row(
                        children: [
                          Icon(Icons.group_outlined, size: 18, color: colorScheme.onSurfaceVariant),
                          const Gap(6),
                          Text(
                            '${project.memberIds.length} thành viên',
                            style: GoogleFonts.nunito(
                              color: colorScheme.onSurfaceVariant,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ==========================================
  // TAB 2: ĐỒNG ĐỘI (HỘP THƯ INBOX)
  // ==========================================
  Widget _buildTeamTab(BuildContext context, WidgetRef ref, ColorScheme colorScheme) {
    final chatRoomsAsync = ref.watch(userChatRoomsProvider);
    final usersAsync = ref.watch(usersStreamProvider);
    final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

    return chatRoomsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, stack) => Center(child: Text('Lỗi tải danh sách: $err')),
      data: (chatRooms) {
        if (chatRooms.isEmpty) {
          return Center(
            child: Text(
              'Chưa có cuộc trò chuyện nào 🌸',
              style: GoogleFonts.nunito(color: colorScheme.onSurfaceVariant),
            ),
          );
        }

        return usersAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, st) => const SizedBox.shrink(),
          data: (users) {
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: chatRooms.length,
              itemBuilder: (context, index) {
                final room = chatRooms[index];
                final isGroup = room['isGroup'] == true;

                String title = '';
                String avatarUrl = '';
                String targetId = '';
                Map<String, dynamic> otherUser = const {};

                if (isGroup) {
                  title = (room['groupName'] ?? 'Nhóm').toString();
                  avatarUrl = (room['groupAvatar'] ?? '').toString();
                  targetId = (room['roomId'] ?? '').toString();
                } else {
                  final members = List<dynamic>.from(room['users'] ?? []);
                  final otherUid = members
                      .firstWhere((id) => id != currentUserId, orElse: () => '')
                      .toString();
                  targetId = otherUid;
                  otherUser = users.firstWhere(
                    (u) => u['uid'] == otherUid,
                    orElse: () => <String, dynamic>{},
                  );
                  title = (otherUser['name'] ?? 'Ẩn danh').toString();
                  avatarUrl = (otherUser['avatar'] ?? '').toString();
                }

                final lastMessage =
                    (room['lastMessage'] ?? 'Bắt đầu cuộc trò chuyện mới').toString();
                final isUnread =
                    !List<String>.from(room['lastMessageReadBy'] ?? []).contains(currentUserId);
                final isMuted =
                    List<String>.from(room['mutedBy'] ?? []).contains(currentUserId);
                final initial = title.trim().isNotEmpty ? title.trim()[0].toUpperCase() : '?';

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: colorScheme.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: Stack(
                      children: [
                        CircleAvatar(
                          radius: 26,
                          backgroundColor: colorScheme.primary.withValues(alpha: 0.2),
                          backgroundImage: avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                          child: avatarUrl.isEmpty
                              ? (isGroup
                                  ? Icon(Icons.group, color: colorScheme.primary)
                                  : Text(initial))
                              : null,
                        ),
                        if (!isGroup && otherUser['isOnline'] == true)
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                color: Colors.green,
                                shape: BoxShape.circle,
                                border: Border.all(color: colorScheme.surface, width: 2),
                              ),
                            ),
                          ),
                      ],
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.nunito(
                              fontWeight: isUnread ? FontWeight.w900 : FontWeight.bold,
                              fontSize: 16,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                        if (isMuted)
                          Icon(
                            Icons.notifications_off_rounded,
                            size: 16,
                            color: colorScheme.onSurfaceVariant,
                          ),
                      ],
                    ),
                    subtitle: Text(
                      lastMessage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.nunito(
                        fontSize: 14,
                        fontWeight: isUnread ? FontWeight.w900 : FontWeight.normal,
                        color: isUnread ? colorScheme.onSurface : colorScheme.onSurfaceVariant,
                      ),
                    ),
                    trailing: isUnread
                        ? Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: colorScheme.primary,
                              shape: BoxShape.circle,
                            ),
                          )
                        : null,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ChatScreen(
                            receiverId: targetId,
                            receiverName: title,
                            receiverAvatar: avatarUrl,
                            isGroup: isGroup,
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  // ==========================================
  // TAB 3: VIỆC CỦA TÔI
  // ==========================================
  Widget _buildMyTasksTab(BuildContext context, WidgetRef ref, ColorScheme colorScheme) {
    final myTasksAsync = ref.watch(myActiveTasksProvider);

    return myTasksAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, stack) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.lock_outline_rounded, color: Colors.red, size: 48),
              const Gap(16),
              Text(
                'Lỗi truy cập dữ liệu.\nCó thể bạn chưa bật quyền Firestore!',
                textAlign: TextAlign.center,
                style: GoogleFonts.nunito(color: Colors.red.shade700, fontSize: 16),
              ),
            ],
          ),
        ),
      ),
      data: (tasks) {
        if (tasks.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.task_alt_rounded,
                  size: 64,
                  color: colorScheme.primary.withValues(alpha: 0.5),
                ),
                const Gap(16),
                Text(
                  'Tuyệt vời! Bạn đã hoàn thành\nmọi công việc được giao 🎉',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.nunito(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: tasks.length,
          itemBuilder: (context, index) {
            final task = tasks[index];
            final isOverdue = task.deadline != null && task.deadline!.isBefore(DateTime.now());

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: isOverdue
                      ? Colors.red.shade300
                      : colorScheme.primary.withValues(alpha: 0.15),
                ),
              ),
              elevation: 0,
              color: colorScheme.surface,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: task.status == TaskStatus.inProgress
                        ? Colors.orange.withValues(alpha: 0.18)
                        : task.status == TaskStatus.review
                            ? Colors.purple.withValues(alpha: 0.18)
                            : Colors.blue.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    task.status == TaskStatus.inProgress
                        ? Icons.timelapse_rounded
                        : task.status == TaskStatus.review
                            ? Icons.rate_review_rounded
                            : Icons.list_alt_rounded,
                    color: task.status == TaskStatus.inProgress
                        ? Colors.orange.shade700
                        : task.status == TaskStatus.review
                            ? Colors.purple.shade700
                            : Colors.blue.shade700,
                  ),
                ),
                title: Text(task.title, style: GoogleFonts.nunito(fontWeight: FontWeight.bold)),
                subtitle: Text(
                  task.deadline != null
                      ? 'Hạn: ${task.deadline!.day}/${task.deadline!.month}/${task.deadline!.year}'
                      : 'Không có hạn',
                  style: GoogleFonts.nunito(
                    color: isOverdue ? Colors.red : colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                trailing: Icon(Icons.chevron_right_rounded, color: colorScheme.onSurfaceVariant),
                onTap: () => _openTaskDetail(context, ref, task),
              ),
            );
          },
        );
      },
    );
  }
}
