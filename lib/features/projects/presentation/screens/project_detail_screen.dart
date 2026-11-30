import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/utils/report_service.dart';
import '../../data/models/project_model.dart';
import '../../data/models/task_model.dart';
import '../../data/repositories/task_repository.dart';
import '../project_controller.dart';
import '../widgets/create_task_sheet.dart';
import 'project_settings_screen.dart';

enum ViewType { kanban, calendar, dashboard }

class ProjectDetailScreen extends ConsumerStatefulWidget {
  final ProjectModel project;

  const ProjectDetailScreen({super.key, required this.project});

  @override
  ConsumerState<ProjectDetailScreen> createState() => _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends ConsumerState<ProjectDetailScreen> {
  ViewType _viewType = ViewType.kanban;
  TaskPriority? _filterPriority;
  DateTime _selectedDate = DateTime.now();

  final List<TaskStatus> _columns = [
    TaskStatus.todo,
    TaskStatus.inProgress,
    TaskStatus.review,
    TaskStatus.done,
  ];

  String _getColumnName(TaskStatus status) {
    switch (status) {
      case TaskStatus.todo:
        return 'CẦN LÀM';
      case TaskStatus.inProgress:
        return 'ĐANG LÀM';
      case TaskStatus.review:
        return 'ĐANG DUYỆT';
      case TaskStatus.done:
        return 'HOÀN THÀNH';
    }
  }

  Color _getColumnColor(TaskStatus status) {
    switch (status) {
      case TaskStatus.todo:
        return Colors.grey.shade400;
      case TaskStatus.inProgress:
        return Colors.blue.shade300;
      case TaskStatus.review:
        return Colors.orange.shade300;
      case TaskStatus.done:
        return Colors.green.shade400;
    }
  }

  bool isSameDay(DateTime? d1, DateTime? d2) {
    if (d1 == null || d2 == null) return false;
    return d1.year == d2.year && d1.month == d2.month && d1.day == d2.day;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final liveProject =
        ref.watch(projectStreamProvider(widget.project.id)).valueOrNull ?? widget.project;
    final projectColor = ProjectModel.parseColor(liveProject.colorHex);
    final tasksAsync = ref.watch(projectTasksProvider(liveProject.id));

    return Scaffold(
      appBar: AppBar(
        backgroundColor: projectColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          liveProject.name,
          style: GoogleFonts.nunito(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        actions: [
          PopupMenuButton<TaskPriority?>(
            icon: Icon(
              Icons.filter_list_rounded,
              color: _filterPriority == null ? Colors.white : Colors.amberAccent,
            ),
            tooltip: 'Lọc độ ưu tiên',
            onSelected: (val) => setState(() => _filterPriority = val),
            itemBuilder: (context) => const [
              PopupMenuItem(value: null, child: Text('Hiển thị tất cả')),
              PopupMenuItem(value: TaskPriority.high, child: Text('🔴 Quan trọng cao')),
              PopupMenuItem(value: TaskPriority.medium, child: Text('🟠 Bình thường')),
              PopupMenuItem(value: TaskPriority.low, child: Text('🟢 Ưu tiên thấp')),
            ],
          ),
          PopupMenuButton<ViewType>(
            icon: const Icon(Icons.view_quilt_rounded, color: Colors.white),
            tooltip: 'Đổi góc nhìn',
            onSelected: (val) => setState(() => _viewType = val),
            itemBuilder: (context) => const [
              PopupMenuItem(value: ViewType.kanban, child: Text('📋 Bảng Kanban')),
              PopupMenuItem(value: ViewType.calendar, child: Text('📅 Lịch')),
              PopupMenuItem(value: ViewType.dashboard, child: Text('📊 Thống kê (Dashboard)')),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.settings, color: Colors.white),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ProjectSettingsScreen(project: liveProject),
              ),
            ),
          ),
        ],
      ),
      body: tasksAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.lock_outline_rounded, color: Colors.red, size: 48),
              const Gap(16),
              Text(
                'Không có quyền truy cập dữ liệu.\nVui lòng kiểm tra Firebase Rules!',
                textAlign: TextAlign.center,
                style: GoogleFonts.nunito(color: Colors.red.shade700, fontSize: 16),
              ),
            ],
          ),
        ),
        data: (allTasks) {
          var displayTasks = allTasks;
          if (_filterPriority != null) {
            displayTasks = displayTasks.where((t) => t.priority == _filterPriority).toList();
          }

          Widget activeView;
          switch (_viewType) {
            case ViewType.kanban:
              activeView = _buildKanbanView(displayTasks, liveProject);
              break;
            case ViewType.calendar:
              activeView = _buildCalendarView(displayTasks, projectColor, liveProject);
              break;
            case ViewType.dashboard:
              activeView = _buildDashboardView(displayTasks, liveProject);
              break;
          }

          return Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: projectColor.withValues(alpha: 0.12),
                  border: Border(bottom: BorderSide(color: projectColor.withValues(alpha: 0.3))),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${displayTasks.length} Công việc ${_filterPriority != null ? "(Đã lọc)" : ""}',
                      style: GoogleFonts.nunito(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: projectColor,
                        foregroundColor: Colors.white,
                        elevation: 0,
                      ),
                      onPressed: () => showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        builder: (context) => CreateTaskSheet(project: liveProject),
                      ),
                      icon: const Icon(Icons.add_task_rounded, size: 18),
                      label: Text('Thêm Task', style: GoogleFonts.nunito(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
              Expanded(child: activeView),
            ],
          );
        },
      ),
    );
  }

  // ==========================================
  // GIAO DIỆN BẢNG KÉO THẢ (KANBAN VIEW)
  // ==========================================
  Widget _buildKanbanView(List<TaskModel> displayTasks, ProjectModel liveProject) {
    final colorScheme = Theme.of(context).colorScheme;
    return ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(16),
      itemCount: _columns.length,
      itemBuilder: (context, colIndex) {
        final status = _columns[colIndex];
        final columnTasks = displayTasks.where((t) => t.status == status).toList();

        return Container(
          width: 280,
          margin: const EdgeInsets.only(right: 16),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: _getColumnColor(status).withValues(alpha: 0.28),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _getColumnName(status),
                      style: GoogleFonts.nunito(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${columnTasks.length}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: DragTarget<TaskModel>(
                  onWillAcceptWithDetails: (details) => details.data.status != status,
                  onAcceptWithDetails: (details) {
                    ref.read(taskRepositoryProvider).updateTaskStatus(details.data.id, status);
                  },
                  builder: (context, candidateData, rejectedData) {
                    return Container(
                      color: candidateData.isNotEmpty
                          ? _getColumnColor(status).withValues(alpha: 0.12)
                          : Colors.transparent,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: columnTasks.length,
                        itemBuilder: (context, taskIndex) {
                          final task = columnTasks[taskIndex];
                          return LongPressDraggable<TaskModel>(
                            data: task,
                            feedback: Material(
                              elevation: 8,
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(
                                width: 260,
                                child: _buildTaskCard(task, liveProject, isDragging: true),
                              ),
                            ),
                            childWhenDragging: Opacity(
                              opacity: 0.3,
                              child: _buildTaskCard(task, liveProject),
                            ),
                            child: _buildTaskCard(task, liveProject),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ==========================================
  // GIAO DIỆN LỊCH (CALENDAR VIEW)
  // ==========================================
  Widget _buildCalendarView(
    List<TaskModel> displayTasks,
    Color projectColor,
    ProjectModel liveProject,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final tasksOnSelectedDate =
        displayTasks.where((t) => isSameDay(t.deadline, _selectedDate)).toList();

    return Column(
      children: [
        Card(
          margin: const EdgeInsets.all(16),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
          child: Theme(
            data: Theme.of(context).copyWith(
              colorScheme: colorScheme.copyWith(primary: projectColor),
            ),
            child: CalendarDatePicker(
              initialDate: _selectedDate,
              firstDate: DateTime(2020),
              lastDate: DateTime(2030),
              onDateChanged: (newDate) => setState(() => _selectedDate = newDate),
            ),
          ),
        ),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Công việc tới hạn ngày ${_selectedDate.day}/${_selectedDate.month}',
                  style: GoogleFonts.nunito(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Gap(12),
                if (tasksOnSelectedDate.isEmpty)
                  Expanded(
                    child: Center(
                      child: Text(
                        'Không có công việc nào tới hạn vào ngày này 🏖️',
                        style: GoogleFonts.nunito(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: ListView.builder(
                      itemCount: tasksOnSelectedDate.length,
                      itemBuilder: (context, index) =>
                          _buildTaskCard(tasksOnSelectedDate[index], liveProject),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // GIAO DIỆN THỐNG KÊ (DASHBOARD)
  // ==========================================
  Widget _buildDashboardView(List<TaskModel> tasks, ProjectModel liveProject) {
    if (tasks.isEmpty) {
      return const Center(child: Text('Chưa có dữ liệu thống kê.'));
    }

    final int todo = tasks.where((t) => t.status == TaskStatus.todo).length;
    final int inProgress = tasks.where((t) => t.status == TaskStatus.inProgress).length;
    final int review = tasks.where((t) => t.status == TaskStatus.review).length;
    final int done = tasks.where((t) => t.status == TaskStatus.done).length;

    final List<PieChartSectionData> sections = [];
    if (todo > 0) {
      sections.add(
        PieChartSectionData(
          color: Colors.grey.shade400,
          value: todo.toDouble(),
          title: '$todo\nCần làm',
          radius: 80,
          titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      );
    }
    if (inProgress > 0) {
      sections.add(
        PieChartSectionData(
          color: Colors.blue.shade400,
          value: inProgress.toDouble(),
          title: '$inProgress\nĐang làm',
          radius: 80,
          titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      );
    }
    if (review > 0) {
      sections.add(
        PieChartSectionData(
          color: Colors.orange.shade400,
          value: review.toDouble(),
          title: '$review\nReview',
          radius: 80,
          titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      );
    }
    if (done > 0) {
      sections.add(
        PieChartSectionData(
          color: Colors.green.shade400,
          value: done.toDouble(),
          title: '$done\nXong',
          radius: 80,
          titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Text(
            'Thống kê trạng thái Công việc',
            style: GoogleFonts.nunito(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const Gap(20),
          SizedBox(
            height: 250,
            child: PieChart(
              PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 40,
                sections: sections,
              ),
            ),
          ),
          const Gap(20),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            alignment: WrapAlignment.center,
            children: [
              _buildLegendItem('Cần làm', Colors.grey.shade400),
              _buildLegendItem('Đang làm', Colors.blue.shade400),
              _buildLegendItem('Review', Colors.orange.shade400),
              _buildLegendItem('Hoàn thành', Colors.green.shade400),
            ],
          ),
          const Gap(40),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Đang tạo báo cáo PDF...')),
                );
                try {
                  await ReportService.generateProjectReport(liveProject, tasks);
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Lỗi xuất báo cáo PDF: $e')),
                  );
                }
              },
              icon: const Icon(Icons.picture_as_pdf_rounded, color: Colors.red),
              label: Text(
                'Xuất báo cáo PDF',
                style: GoogleFonts.nunito(fontWeight: FontWeight.bold, color: Colors.red),
              ),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                side: const BorderSide(color: Colors.red),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(String title, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 16, height: 16, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const Gap(8),
        Text(title, style: GoogleFonts.nunito(fontSize: 14)),
      ],
    );
  }

  // ==========================================
  // GIAO DIỆN THẺ TASK
  // ==========================================
  Widget _buildTaskCard(TaskModel task, ProjectModel liveProject, {bool isDragging = false}) {
    final colorScheme = Theme.of(context).colorScheme;
    final doneChecklist = task.checklist.where((i) => i.isDone).length;

    return GestureDetector(
      onTap: () {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (context) => CreateTaskSheet(project: liveProject, taskId: task.id),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colorScheme.outlineVariant),
          boxShadow: isDragging
              ? const [BoxShadow(color: Colors.black26, blurRadius: 10)]
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: task.priority == TaskPriority.high
                        ? Colors.red.withValues(alpha: 0.15)
                        : task.priority == TaskPriority.medium
                            ? Colors.orange.withValues(alpha: 0.15)
                            : Colors.green.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    task.priority.name.toUpperCase(),
                    style: GoogleFonts.nunito(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: task.priority == TaskPriority.high
                          ? Colors.red.shade700
                          : task.priority == TaskPriority.medium
                              ? Colors.orange.shade700
                              : Colors.green.shade700,
                    ),
                  ),
                ),
                if (_viewType == ViewType.calendar)
                  Text(
                    _getColumnName(task.status),
                    style: GoogleFonts.nunito(
                      fontSize: 10,
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
            if (task.tags.isNotEmpty) ...[
              const Gap(8),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: task.tags
                    .map(
                      (tag) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.blue.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          tag,
                          style: GoogleFonts.nunito(
                            fontSize: 10,
                            color: Colors.blue.shade700,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
            const Gap(8),
            Text(task.title, style: GoogleFonts.nunito(fontWeight: FontWeight.bold, fontSize: 16)),
            if (task.description.isNotEmpty) ...[
              const Gap(4),
              Text(
                task.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.nunito(color: colorScheme.onSurfaceVariant, fontSize: 13),
              ),
            ],
            const Gap(12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (task.checklist.isNotEmpty)
                  Row(
                    children: [
                      Icon(
                        Icons.check_box_outlined,
                        size: 14,
                        color: doneChecklist == task.checklist.length
                            ? Colors.green
                            : colorScheme.onSurfaceVariant,
                      ),
                      const Gap(4),
                      Text(
                        '$doneChecklist/${task.checklist.length}',
                        style: GoogleFonts.nunito(
                          color: doneChecklist == task.checklist.length
                              ? Colors.green
                              : colorScheme.onSurfaceVariant,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  )
                else
                  const SizedBox.shrink(),
                if (task.assigneeIds.isNotEmpty)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 12,
                        backgroundColor: colorScheme.primary.withValues(alpha: 0.18),
                        child: Icon(Icons.person, size: 14, color: colorScheme.primary),
                      ),
                      if (task.assigneeIds.length > 1) ...[
                        const Gap(4),
                        Text(
                          '+${task.assigneeIds.length - 1}',
                          style: GoogleFonts.nunito(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
