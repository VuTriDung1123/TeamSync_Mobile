import 'dart:io';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import '../../features/projects/data/models/project_model.dart';
import '../../features/projects/data/models/task_model.dart';

class ReportService {
  static Future<void> generateProjectReport(ProjectModel project, List<TaskModel> tasks) async {
    final pdf = pw.Document();

    // Thống kê
    final completedTasks = tasks.where((t) => t.status == TaskStatus.done).length;
    final inProgressTasks = tasks.where((t) => t.status == TaskStatus.inProgress).length;
    final todoTasks = tasks.where((t) => t.status == TaskStatus.todo).length;

    // TODO: Load font hỗ trợ tiếng Việt nếu cần
    // final fontData = await rootBundle.load("assets/fonts/Nunito-Regular.ttf");
    // final ttf = pw.Font.ttf(fontData);
    
    // Tạm thời dùng font mặc định không dấu hoặc chờ có font

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('Bao cao tien do du an: ${project.name}', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 10),
              pw.Text('Mo ta: ${project.description}', style: const pw.TextStyle(fontSize: 14)),
              pw.SizedBox(height: 20),
              pw.Text('Thong ke cong viec:', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 10),
              pw.Text('- Hoan thanh: $completedTasks'),
              pw.Text('- Dang thuc hien: $inProgressTasks'),
              pw.Text('- Chua bat dau: $todoTasks'),
              pw.SizedBox(height: 20),
              pw.Text('Danh sach cong viec:', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 10),
              pw.ListView.builder(
                itemCount: tasks.length,
                itemBuilder: (context, index) {
                  final task = tasks[index];
                  return pw.Padding(
                    padding: const pw.EdgeInsets.only(bottom: 5),
                    child: pw.Text('${index + 1}. ${task.title} - ${task.status.toString().split('.').last}')
                  );
                },
              ),
            ],
          );
        },
      ),
    );

    final output = await getTemporaryDirectory();
    final file = File('${output.path}/report_${project.id}.pdf');
    await file.writeAsBytes(await pdf.save());

    // Mở file
    await OpenFilex.open(file.path);
  }
}
