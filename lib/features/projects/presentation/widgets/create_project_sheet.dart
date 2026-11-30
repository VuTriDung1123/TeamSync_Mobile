import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models/project_model.dart';
import '../../data/repositories/project_repository.dart';

class CreateProjectSheet extends ConsumerStatefulWidget {
  const CreateProjectSheet({super.key});

  @override
  ConsumerState<CreateProjectSheet> createState() => _CreateProjectSheetState();
}

class _CreateProjectSheetState extends ConsumerState<CreateProjectSheet> {
  final _nameController = TextEditingController();
  final _descController = TextEditingController();

  final List<String> _colors = ['#FFB7B2', '#A2C2E6', '#FFDAC1', '#C5A3FF', '#B5EAD7'];
  String _selectedColor = '#FFB7B2';
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập tên dự án!')),
      );
      return;
    }

    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) return;

    setState(() => _isLoading = true);
    try {
      final newProject = ProjectModel(
        id: '',
        name: name,
        description: _descController.text.trim(),
        colorHex: _selectedColor,
        memberIds: [uid],
        roles: {uid: 'owner'},
        createdAt: DateTime.now(),
        createdBy: uid,
      );

      await ref.read(projectRepositoryProvider).createProject(newProject);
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
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 24,
        right: 24,
        top: 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tạo Dự án mới',
              style: GoogleFonts.nunito(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const Gap(20),
            TextField(
              controller: _nameController,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Tên dự án',
                hintText: 'VD: Ứng dụng TeamSync Mobile...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const Gap(16),
            TextField(
              controller: _descController,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Mô tả ngắn',
                hintText: 'Mô tả mục tiêu, thành viên hoặc phạm vi dự án...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const Gap(16),
            Text('Chọn màu đặc trưng:', style: GoogleFonts.nunito(fontWeight: FontWeight.bold)),
            const Gap(8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: _colors.map((colorStr) {
                final color = ProjectModel.parseColor(colorStr);
                final isSelected = _selectedColor == colorStr;
                return GestureDetector(
                  onTap: () => setState(() => _selectedColor = colorStr),
                  child: CircleAvatar(
                    backgroundColor: color,
                    radius: 20,
                    child: isSelected ? const Icon(Icons.check, color: Colors.black54) : null,
                  ),
                );
              }).toList(),
            ),
            const Gap(24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _submit,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: colorScheme.primary,
                  foregroundColor: colorScheme.onPrimary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _isLoading
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colorScheme.onPrimary,
                        ),
                      )
                    : Text(
                        'TẠO DỰ ÁN',
                        style: GoogleFonts.nunito(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
              ),
            ),
            const Gap(24),
          ],
        ),
      ),
    );
  }
}
