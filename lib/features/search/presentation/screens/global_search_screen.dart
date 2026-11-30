import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../chat/presentation/screens/chat_screen.dart';
import '../../../projects/data/models/task_model.dart';
import '../../../projects/data/repositories/project_repository.dart';
import '../../../projects/presentation/widgets/create_task_sheet.dart';
import '../../data/search_repository.dart';

class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends ConsumerState<GlobalSearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openTask(TaskModel task) async {
    final project = await ref.read(projectRepositoryProvider).getProjectById(task.projectId);
    if (!mounted) return;
    if (project == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không tìm thấy dự án của công việc này!')),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => CreateTaskSheet(project: project, taskId: task.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: colorScheme.surface,
        elevation: 1,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: colorScheme.onSurface),
          onPressed: () => Navigator.pop(context),
        ),
        title: TextField(
          controller: _searchController,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Tìm kiếm công việc, tin nhắn...',
            border: InputBorder.none,
          ),
          onSubmitted: (val) => setState(() => _query = val.trim()),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.search, color: colorScheme.onSurface),
            onPressed: () => setState(() => _query = _searchController.text.trim()),
          ),
        ],
      ),
      body: _query.isEmpty
          ? Center(
              child: Text(
                'Gõ nội dung cần tìm 🌸',
                style: GoogleFonts.nunito(color: colorScheme.onSurfaceVariant),
              ),
            )
          : DefaultTabController(
              length: 2,
              child: Column(
                children: [
                  TabBar(
                    labelColor: colorScheme.primary,
                    unselectedLabelColor: colorScheme.onSurfaceVariant,
                    indicatorColor: colorScheme.primary,
                    tabs: const [
                      Tab(text: 'Công việc'),
                      Tab(text: 'Tin nhắn'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _buildTaskResults(colorScheme),
                        _buildMessageResults(colorScheme),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildTaskResults(ColorScheme colorScheme) {
    final tasksAsync = ref.watch(globalSearchTasksProvider(_query));

    return tasksAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, st) => Center(child: Text('Lỗi: $e')),
      data: (tasks) {
        if (tasks.isEmpty) return const Center(child: Text('Không tìm thấy công việc nào.'));

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: tasks.length,
          itemBuilder: (context, index) {
            final task = tasks[index];
            return Card(
              color: colorScheme.surface,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: colorScheme.outlineVariant),
              ),
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                title: Text(task.title, style: GoogleFonts.nunito(fontWeight: FontWeight.bold)),
                subtitle: task.description.isNotEmpty
                    ? Text(task.description, maxLines: 2, overflow: TextOverflow.ellipsis)
                    : null,
                trailing: Icon(Icons.chevron_right_rounded, color: colorScheme.onSurfaceVariant),
                onTap: () => _openTask(task),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildMessageResults(ColorScheme colorScheme) {
    final messagesAsync = ref.watch(globalSearchMessagesProvider(_query));

    return messagesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, st) => Center(child: Text('Lỗi: $e')),
      data: (results) {
        if (results.isEmpty) return const Center(child: Text('Không tìm thấy tin nhắn nào.'));

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: results.length,
          itemBuilder: (context, index) {
            final item = results[index];
            final msg = item.message;
            final timeStr =
                '${msg.createdAt.day}/${msg.createdAt.month} ${msg.createdAt.hour.toString().padLeft(2, '0')}:${msg.createdAt.minute.toString().padLeft(2, '0')}';

            return Card(
              color: colorScheme.surface,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: colorScheme.outlineVariant),
              ),
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: colorScheme.primary.withValues(alpha: 0.15),
                  child: Icon(
                    item.isGroup ? Icons.group_rounded : Icons.message_rounded,
                    color: colorScheme.primary,
                  ),
                ),
                title: Text(
                  item.roomTitle,
                  style: GoogleFonts.nunito(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: colorScheme.primary,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(msg.text, maxLines: 2, overflow: TextOverflow.ellipsis),
                    Text(
                      timeStr,
                      style: GoogleFonts.nunito(
                        fontSize: 11,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                trailing: Icon(Icons.chevron_right_rounded, color: colorScheme.onSurfaceVariant),
                onTap: () {
                  if (item.targetId.isEmpty) return;
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatScreen(
                        receiverId: item.targetId,
                        receiverName: item.roomTitle,
                        receiverAvatar: item.roomAvatar,
                        isGroup: item.isGroup,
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
  }
}
