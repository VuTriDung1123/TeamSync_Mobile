import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../features/auth/data/user_repository.dart';
import '../../data/models/project_model.dart';
import '../../data/models/task_model.dart';
import '../../data/repositories/task_repository.dart';
import '../project_controller.dart';

class CreateTaskSheet extends ConsumerStatefulWidget {
  final ProjectModel project;
  final String? taskId;

  const CreateTaskSheet({super.key, required this.project, this.taskId});

  @override
  ConsumerState<CreateTaskSheet> createState() => _CreateTaskSheetState();
}

class _CreateTaskSheetState extends ConsumerState<CreateTaskSheet> {
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _checklistController = TextEditingController();

  List<String> _selectedAssigneeIds = [];
  DateTime? _selectedDeadline;
  TaskPriority _selectedPriority = TaskPriority.medium;
  List<String> _selectedTags = [];
  List<ChecklistItem> _checklist = [];

  bool _isLoading = false;
  bool _isDataLoaded = false;

  final List<String> _availableTags = ['Thiết kế', 'Lập trình', 'Lỗi (Bug)', 'Gấp', 'Họp'];

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _checklistController.dispose();
    super.dispose();
  }

  void _populateData(TaskModel task) {
    if (!_isDataLoaded) {
      _titleController.text = task.title;
      _descController.text = task.description;
      _selectedAssigneeIds = List<String>.from(task.assigneeIds);
      _selectedDeadline = task.deadline;
      _selectedPriority = task.priority;
      _selectedTags = List<String>.from(task.tags);
      _checklist = task.checklist.map((item) => item.copy()).toList();
      _isDataLoaded = true;
    }
  }

  Future<void> _syncChecklistRealtime() async {
    if (widget.taskId == null) return;
    try {
      await ref.read(taskRepositoryProvider).updateTaskDetails(widget.taskId!, {
        'checklist': _checklist.map((e) => e.toMap()).toList(),
      });
    } catch (_) {}
  }

  void _addChecklistItem() {
    final text = _checklistController.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _checklist.add(
        ChecklistItem(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          title: text,
        ),
      );
      _checklistController.clear();
    });
    _syncChecklistRealtime();
  }

  Future<void> _pickDeadline() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDeadline ?? DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime(2030),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDeadline = picked);
    }
  }

  Future<void> _confirmDelete() async {
    if (widget.taskId == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa công việc?'),
        content: const Text('Hành động này không thể hoàn tác.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('HỦY'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('XÓA', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(taskRepositoryProvider).deleteTask(widget.taskId!);
      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập tên công việc!')),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

      if (widget.taskId == null) {
        final newTask = TaskModel(
          id: '',
          projectId: widget.project.id,
          title: title,
          description: _descController.text.trim(),
          status: TaskStatus.todo,
          priority: _selectedPriority,
          assigneeIds: _selectedAssigneeIds,
          tags: _selectedTags,
          checklist: _checklist,
          deadline: _selectedDeadline,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          createdBy: currentUserId,
        );
        await ref.read(taskRepositoryProvider).createTask(newTask);
      } else {
        await ref.read(taskRepositoryProvider).updateTaskDetails(widget.taskId!, {
          'title': title,
          'description': _descController.text.trim(),
          'priority': _selectedPriority.name,
          'assigneeIds': _selectedAssigneeIds,
          'tags': _selectedTags,
          'checklist': _checklist.map((e) => e.toMap()).toList(),
          'deadline': _selectedDeadline != null ? Timestamp.fromDate(_selectedDeadline!) : null,
        });
      }

      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
    final liveProject = ref.watch(projectStreamProvider(widget.project.id)).valueOrNull ?? widget.project;
    final allUsersAsync = ref.watch(allUsersStreamProvider);

    if (widget.taskId != null) {
      final taskStream = ref.watch(singleTaskProvider(widget.taskId!));
      taskStream.whenData((task) {
        if (task != null) _populateData(task);
      });
    }

    final int doneCount = _checklist.where((item) => item.isDone).length;
    final double progress = _checklist.isEmpty ? 0.0 : doneCount / _checklist.length;

    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 24,
        right: 24,
        top: 24,
      ),
      height: MediaQuery.of(context).size.height * 0.88,
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.taskId == null ? 'Thêm công việc' : 'Chi tiết công việc',
                  style: GoogleFonts.nunito(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                if (widget.taskId != null)
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                    onPressed: _confirmDelete,
                  ),
              ],
            ),
            const Gap(16),

            // 1. Tiêu đề & Mô tả
            TextField(
              controller: _titleController,
              decoration: InputDecoration(
                labelText: 'Tên công việc',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const Gap(16),
            TextField(
              controller: _descController,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Mô tả',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const Gap(16),

            // 2. Độ ưu tiên (Priority)
            Text('Mức độ ưu tiên', style: GoogleFonts.nunito(fontWeight: FontWeight.bold)),
            const Gap(8),
            Wrap(
              spacing: 8,
              children: TaskPriority.values.map((p) {
                final Color pColor = p == TaskPriority.high
                    ? Colors.red
                    : (p == TaskPriority.medium ? Colors.orange : Colors.green);
                final bool isSelected = _selectedPriority == p;
                return ChoiceChip(
                  label: Text(
                    p.name.toUpperCase(),
                    style: GoogleFonts.nunito(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: isSelected ? pColor : colorScheme.onSurfaceVariant,
                    ),
                  ),
                  selected: isSelected,
                  selectedColor: pColor.withValues(alpha: 0.2),
                  onSelected: (_) => setState(() => _selectedPriority = p),
                );
              }).toList(),
            ),
            const Gap(16),

            // 3. Người phụ trách (hỗ trợ cả chính mình & nhiều người)
            Text('Người phụ trách', style: GoogleFonts.nunito(fontWeight: FontWeight.bold)),
            const Gap(8),
            allUsersAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => const Text('Không thể tải danh sách thành viên'),
              data: (users) {
                final members =
                    users.where((u) => liveProject.memberIds.contains(u['uid'])).toList();
                if (members.isEmpty) {
                  return Text(
                    'Chưa có thành viên trong dự án.',
                    style: GoogleFonts.nunito(color: colorScheme.onSurfaceVariant),
                  );
                }

                return Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: members.map((u) {
                    final uid = (u['uid'] ?? '').toString();
                    final name = (u['name'] ?? 'Ẩn danh').toString();
                    final isMe = uid == currentUserId;
                    final isSelected = _selectedAssigneeIds.contains(uid);

                    return FilterChip(
                      label: Text(isMe ? '$name (Bạn)' : name),
                      selected: isSelected,
                      selectedColor: colorScheme.primary.withValues(alpha: 0.2),
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            if (!_selectedAssigneeIds.contains(uid)) {
                              _selectedAssigneeIds.add(uid);
                            }
                          } else {
                            _selectedAssigneeIds.remove(uid);
                          }
                        });
                      },
                    );
                  }).toList(),
                );
              },
            ),
            const Gap(16),

            // 4. Hạn chót (Deadline)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.calendar_month_rounded),
                    label: Text(
                      _selectedDeadline == null
                          ? 'Chọn hạn chót (Deadline)'
                          : 'Hạn chót: ${DateFormat('dd/MM/yyyy').format(_selectedDeadline!)}',
                    ),
                    onPressed: _pickDeadline,
                  ),
                ),
                if (_selectedDeadline != null) ...[
                  const Gap(8),
                  IconButton(
                    tooltip: 'Xóa hạn chót',
                    icon: const Icon(Icons.clear_rounded),
                    onPressed: () => setState(() => _selectedDeadline = null),
                  ),
                ],
              ],
            ),
            const Gap(16),

            // 5. Nhãn dán (Tags)
            Text('Nhãn dán', style: GoogleFonts.nunito(fontWeight: FontWeight.bold)),
            const Gap(8),
            Wrap(
              spacing: 8,
              children: _availableTags
                  .map(
                    (tag) => FilterChip(
                      label: Text(tag),
                      selected: _selectedTags.contains(tag),
                      selectedColor: colorScheme.primary.withValues(alpha: 0.2),
                      onSelected: (val) => setState(
                        () => val ? _selectedTags.add(tag) : _selectedTags.remove(tag),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const Gap(20),

            // 6. Checklist + Thanh tiến trình LinearProgressIndicator (Đặc tả 3.4)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Checklist công việc', style: GoogleFonts.nunito(fontWeight: FontWeight.bold)),
                Text(
                  '$doneCount/${_checklist.length}',
                  style: GoogleFonts.nunito(
                    fontWeight: FontWeight.bold,
                    color: progress == 1.0 && _checklist.isNotEmpty
                        ? Colors.green
                        : colorScheme.primary,
                  ),
                ),
              ],
            ),
            const Gap(8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: colorScheme.surfaceContainerHighest,
                color: progress == 1.0 && _checklist.isNotEmpty
                    ? Colors.green
                    : colorScheme.primary,
              ),
            ),
            const Gap(8),
            ..._checklist.asMap().entries.map((entry) {
              final idx = entry.key;
              final item = entry.value;
              return CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: Colors.green,
                title: Text(
                  item.title,
                  style: TextStyle(
                    decoration: item.isDone ? TextDecoration.lineThrough : null,
                    color: item.isDone ? colorScheme.onSurfaceVariant : colorScheme.onSurface,
                  ),
                ),
                value: item.isDone,
                secondary: IconButton(
                  icon: Icon(Icons.close_rounded, size: 18, color: colorScheme.onSurfaceVariant),
                  onPressed: () {
                    setState(() => _checklist.removeAt(idx));
                    _syncChecklistRealtime();
                  },
                ),
                onChanged: (v) {
                  setState(() => _checklist[idx].isDone = v ?? false);
                  _syncChecklistRealtime();
                },
              );
            }),
            const Gap(8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _checklistController,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _addChecklistItem(),
                    decoration: InputDecoration(
                      hintText: 'Thêm việc con...',
                      filled: true,
                      fillColor: colorScheme.surfaceContainerHighest,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                  ),
                ),
                const Gap(8),
                IconButton(
                  style: IconButton.styleFrom(
                    backgroundColor: colorScheme.primary,
                    foregroundColor: colorScheme.onPrimary,
                  ),
                  icon: const Icon(Icons.add_rounded),
                  onPressed: _addChecklistItem,
                ),
              ],
            ),
            const Gap(28),

            // 7. Nút Gửi / Lưu
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: colorScheme.primary,
                  foregroundColor: colorScheme.onPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _isLoading ? null : _submit,
                child: _isLoading
                    ? SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          color: colorScheme.onPrimary,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(
                        widget.taskId == null ? 'TẠO CÔNG VIỆC' : 'LƯU THAY ĐỔI',
                        style: GoogleFonts.nunito(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
              ),
            ),
            const Gap(40),
          ],
        ),
      ),
    );
  }
}
