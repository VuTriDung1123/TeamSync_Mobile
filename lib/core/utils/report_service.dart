import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../features/projects/data/models/project_model.dart';
import '../../features/projects/data/models/task_model.dart';

class ReportService {
  static Future<pw.Font?> _loadUnicodeFont() async {
    // 1. Thử font hệ thống Roboto trên Android (hỗ trợ đầy đủ tiếng Việt)
    const systemCandidates = [
      '/system/fonts/Roboto-Regular.ttf',
      '/system/fonts/NotoSans-Regular.ttf',
      'C:/Windows/Fonts/arial.ttf',
    ];
    for (final path in systemCandidates) {
      final f = File(path);
      if (await f.exists()) {
        try {
          final bytes = await f.readAsBytes();
          return pw.Font.ttf(bytes.buffer.asByteData());
        } catch (_) {}
      }
    }

    // 2. Thử tải & cache NotoSans TTF từ Google Fonts nếu có mạng
    try {
      final tempDir = await getTemporaryDirectory();
      final cachedFont = File('${tempDir.path}/NotoSans-Regular.ttf');
      if (!await cachedFont.exists()) {
        await Dio().download(
          'https://github.com/google/fonts/raw/main/ofl/notosans/NotoSans%5Bwdth%2Cwght%5D.ttf',
          cachedFont.path,
        );
      }
      if (await cachedFont.exists()) {
        final bytes = await cachedFont.readAsBytes();
        return pw.Font.ttf(bytes.buffer.asByteData());
      }
    } catch (e) {
      debugPrint('Could not load Unicode font for PDF, falling back to ASCII: $e');
    }
    return null;
  }

  static String _removeDiacritics(String str) {
    const vietnamese =
        'aAeEoOuUiIdDyY'
        'áàạảãâấầậẩẫăắằặẳẵ'
        'ÁÀẠẢÃÂẤẦẬẨẪĂẮẰẶẲẴ'
        'éèẹẻẽêếềệểễ'
        'ÉÈẸẺẼÊẾỀỆỂỄ'
        'óòọỏõôốồộổỗơớờợởỡ'
        'ÓÒỌỎÕÔỐỒỘỔỖƠỚỜỢỞỠ'
        'úùụủũưứừựửữ'
        'ÚÙỤỦŨƯỨỪỰỬỮ'
        'íìịỉĩ'
        'ÍÌỊỈĨ'
        'đĐ'
        'ýỳỵỷỹ'
        'ÝỲỴỶỸ';
    const replacements =
        'aAeEoOuUiIdDyY'
        'aaaaaaaaaaaaaaaaa'
        'AAAAAAAAAAAAAAAAA'
        'eeeeeeeeeee'
        'EEEEEEEEEEE'
        'ooooooooooooooooo'
        'OOOOOOOOOOOOOOOOO'
        'uuuuuuuuuuu'
        'UUUUUUUUUUU'
        'iiiii'
        'IIIII'
        'dD'
        'yyyyy'
        'YYYYY';

    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      final ch = str[i];
      final idx = vietnamese.indexOf(ch);
      if (idx != -1) {
        buffer.write(replacements[idx]);
      } else if (ch.codeUnitAt(0) <= 127) {
        buffer.write(ch);
      } else {
        buffer.write(' ');
      }
    }
    return buffer.toString();
  }

  static String _statusLabel(TaskStatus status, bool unicode) {
    switch (status) {
      case TaskStatus.todo:
        return unicode ? 'Cần làm' : 'Can lam';
      case TaskStatus.inProgress:
        return unicode ? 'Đang làm' : 'Dang lam';
      case TaskStatus.review:
        return unicode ? 'Đang duyệt' : 'Dang duyet';
      case TaskStatus.done:
        return unicode ? 'Hoàn thành' : 'Hoan thanh';
    }
  }

  static Future<void> generateProjectReport(ProjectModel project, List<TaskModel> tasks) async {
    final unicodeFont = await _loadUnicodeFont();
    final bool hasUnicode = unicodeFont != null;
    String t(String input) => hasUnicode ? input : _removeDiacritics(input);

    final pdf = pw.Document(
      theme: hasUnicode
          ? pw.ThemeData.withFont(base: unicodeFont, bold: unicodeFont)
          : pw.ThemeData.base(),
    );

    final totalTasks = tasks.length;
    final completedTasks = tasks.where((task) => task.status == TaskStatus.done).length;
    final reviewTasks = tasks.where((task) => task.status == TaskStatus.review).length;
    final inProgressTasks = tasks.where((task) => task.status == TaskStatus.inProgress).length;
    final todoTasks = tasks.where((task) => task.status == TaskStatus.todo).length;
    final completionPct = totalTasks == 0 ? 0 : ((completedTasks / totalTasks) * 100).round();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            pw.Text(
              t('Báo cáo tiến độ dự án: ${project.name}'),
              style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
            ),
            if (project.description.isNotEmpty) ...[
              pw.SizedBox(height: 8),
              pw.Text(
                t('Mô tả: ${project.description}'),
                style: const pw.TextStyle(fontSize: 13),
              ),
            ],
            pw.SizedBox(height: 16),
            pw.Divider(),
            pw.SizedBox(height: 12),
            pw.Text(
              t('Thống kê công việc ($totalTasks công việc - Hoàn thành $completionPct%):'),
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            pw.Bullet(text: t('Cần làm (Todo): $todoTasks')),
            pw.Bullet(text: t('Đang thực hiện (In Progress): $inProgressTasks')),
            pw.Bullet(text: t('Đang duyệt (Review): $reviewTasks')),
            pw.Bullet(text: t('Hoàn thành (Done): $completedTasks')),
            pw.SizedBox(height: 20),
            pw.Text(
              t('Danh sách công việc:'),
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            if (tasks.isEmpty)
              pw.Text(t('Chưa có công việc nào trong dự án.'))
            else
              ...tasks.asMap().entries.map((entry) {
                final idx = entry.key + 1;
                final task = entry.value;
                final deadlineStr = task.deadline != null
                    ? ' | ${t('Hạn')}: ${task.deadline!.day}/${task.deadline!.month}/${task.deadline!.year}'
                    : '';
                return pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 6),
                  child: pw.Text(
                    '$idx. ${t(task.title)} — [${_statusLabel(task.status, hasUnicode)}] (${task.priority.name.toUpperCase()})$deadlineStr',
                    style: const pw.TextStyle(fontSize: 12),
                  ),
                );
              }),
          ];
        },
      ),
    );

    final output = await getTemporaryDirectory();
    final file = File('${output.path}/report_${project.id}.pdf');
    await file.writeAsBytes(await pdf.save());

    await OpenFilex.open(file.path);
  }
}
