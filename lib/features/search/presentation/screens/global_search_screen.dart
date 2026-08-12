import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gap/gap.dart';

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

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    
    return Scaffold(
      backgroundColor: const Color(0xFFFFF5F7),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        title: TextField(
          controller: _searchController,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Tìm kiếm công việc, tin nhắn...',
            border: InputBorder.none,
          ),
          onSubmitted: (val) {
            setState(() {
              _query = val.trim();
            });
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search, color: Colors.black87),
            onPressed: () {
              setState(() {
                _query = _searchController.text.trim();
              });
            },
          )
        ],
      ),
      body: _query.isEmpty
          ? Center(child: Text('Gõ nội dung cần tìm 🌸', style: GoogleFonts.nunito(color: Colors.grey)))
          : DefaultTabController(
              length: 2,
              child: Column(
                children: [
                  TabBar(
                    labelColor: colorScheme.primary,
                    unselectedLabelColor: Colors.grey,
                    indicatorColor: colorScheme.primary,
                    tabs: const [
                      Tab(text: 'Công việc'),
                      Tab(text: 'Tin nhắn'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _buildTaskResults(),
                        _buildMessageResults(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildTaskResults() {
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
              color: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.grey.shade200)),
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                title: Text(task.title, style: GoogleFonts.nunito(fontWeight: FontWeight.bold)),
                subtitle: Text(task.description, maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                onTap: () {
                  // Mở Task
                },
              ),
            );
          },
        );
      }
    );
  }

  Widget _buildMessageResults() {
    final messagesAsync = ref.watch(globalSearchMessagesProvider(_query));
    
    return messagesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, st) => Center(child: Text('Lỗi: $e')),
      data: (messages) {
        if (messages.isEmpty) return const Center(child: Text('Không tìm thấy tin nhắn nào.'));
        
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: messages.length,
          itemBuilder: (context, index) {
            final msg = messages[index];
            return Card(
              color: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.grey.shade200)),
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.message_rounded)),
                title: Text(msg.text, style: GoogleFonts.nunito()),
                subtitle: Text('${msg.createdAt.day}/${msg.createdAt.month} ${msg.createdAt.hour}:${msg.createdAt.minute}'),
              ),
            );
          },
        );
      }
    );
  }
}
