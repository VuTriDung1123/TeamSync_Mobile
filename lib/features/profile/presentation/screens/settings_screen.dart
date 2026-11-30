import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/utils/theme_provider.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../auth/data/user_repository.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _isUploading = false;

  Future<void> _pickAndUploadAvatar() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery, imageQuality: 50);
    if (pickedFile == null) return;

    if (mounted) setState(() => _isUploading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final file = File(pickedFile.path);
      final dio = Dio();
      final cloudName = dotenv.env['CLOUDINARY_CLOUD_NAME'] ?? '';
      final uploadPreset = dotenv.env['CLOUDINARY_UPLOAD_PRESET'] ?? '';

      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(file.path),
        'upload_preset': uploadPreset,
        'folder': 'teamsync_avatars',
      });

      final response = await dio.post(
        'https://api.cloudinary.com/v1_1/$cloudName/image/upload',
        data: formData,
      );

      final downloadUrl = response.data['secure_url'] as String;

      await user.updatePhotoURL(downloadUrl);
      await user.reload();

      await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
        {'avatar': downloadUrl},
        SetOptions(merge: true),
      );

      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã cập nhật ảnh đại diện thành công!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi tải ảnh: $e')));
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _showEditNameDialog(String currentName) async {
    final controller = TextEditingController(text: currentName);
    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Đổi tên hiển thị', style: GoogleFonts.nunito(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('HỦY')),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('LƯU'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (newName != null && newName.isNotEmpty && newName != currentName) {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      await user.updateDisplayName(newName);
      await user.reload();
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
        {'name': newName},
        SetOptions(merge: true),
      );
      if (mounted) setState(() {});
    }
  }

  Future<void> _showEditStatusDialog(String currentStatus) async {
    final controller = TextEditingController(text: currentStatus);
    final newStatus = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Trạng thái cá nhân', style: GoogleFonts.nunito(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'VD: Đang code sấp mặt...'),
          maxLength: 50,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('HỦY')),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('LƯU'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (newStatus != null) {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
        {'statusMessage': newStatus},
        SetOptions(merge: true),
      );
    }
  }

  Future<void> _showChangePasswordDialog() async {
    final controller = TextEditingController();
    final newPassword = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Đổi mật khẩu', style: GoogleFonts.nunito(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: controller,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Nhập mật khẩu mới'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('HỦY')),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('ĐỔI'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (newPassword != null && newPassword.length >= 6) {
      try {
        await FirebaseAuth.instance.currentUser?.updatePassword(newPassword);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Đổi mật khẩu thành công!')),
          );
        }
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Lỗi: Bạn cần đăng nhập lại trước khi đổi mật khẩu.')),
          );
        }
      }
    } else if (newPassword != null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Mật khẩu phải từ 6 ký tự!')),
        );
      }
    }
  }

  Future<void> _toggleOnlineStatus(bool isOnline) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
      {'isOnline': isOnline},
      SetOptions(merge: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Scaffold(body: Center(child: Text('Lỗi: Không tìm thấy user')));
    }

    final profileAsync = ref.watch(currentUserProfileProvider);
    final profileData = profileAsync.valueOrNull ?? {};

    final currentDisplayName =
        (profileData['name'] as String?)?.isNotEmpty == true
            ? profileData['name'] as String
            : (user.displayName ?? 'Chưa cập nhật tên');
    final avatarUrl =
        (profileData['avatar'] as String?)?.isNotEmpty == true
            ? profileData['avatar'] as String
            : (user.photoURL ?? '');
    final statusMessage = (profileData['statusMessage'] as String?)?.isNotEmpty == true
        ? profileData['statusMessage'] as String
        : 'Đang rảnh...';
    final isOnline = profileData['isOnline'] ?? true;
    final isEmailProvider = user.providerData.any((info) => info.providerId == 'password');
    final initial =
        currentDisplayName.trim().isNotEmpty ? currentDisplayName.trim()[0].toUpperCase() : '?';

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: colorScheme.onSurface),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Hồ sơ của tôi',
          style: GoogleFonts.nunito(color: colorScheme.onSurface, fontWeight: FontWeight.w800),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            Center(
              child: GestureDetector(
                onTap: _isUploading ? null : _pickAndUploadAvatar,
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    CircleAvatar(
                      radius: 55,
                      backgroundColor: colorScheme.primary.withValues(alpha: 0.2),
                      backgroundImage: avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                      child: _isUploading
                          ? const CircularProgressIndicator(color: Colors.white)
                          : (avatarUrl.isEmpty
                              ? Text(
                                  initial,
                                  style: GoogleFonts.nunito(
                                    fontSize: 40,
                                    color: colorScheme.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                )
                              : null),
                    ),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: colorScheme.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: colorScheme.surface, width: 2),
                      ),
                      child: Icon(Icons.camera_alt_rounded, color: colorScheme.onPrimary, size: 16),
                    ),
                  ],
                ),
              ),
            ),
            const Gap(16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  currentDisplayName,
                  style: GoogleFonts.nunito(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                ),
                const Gap(8),
                InkWell(
                  onTap: () => _showEditNameDialog(currentDisplayName),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.edit_rounded, color: colorScheme.primary, size: 16),
                  ),
                ),
              ],
            ),
            Text(
              user.email ?? '',
              style: GoogleFonts.nunito(fontSize: 16, color: colorScheme.onSurfaceVariant),
            ),
            const Gap(32),
            Container(
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.blue.withValues(alpha: 0.12),
                      child: const Icon(Icons.speaker_notes_rounded, color: Colors.blue),
                    ),
                    title: Text('Trạng thái', style: GoogleFonts.nunito(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      statusMessage,
                      style: GoogleFonts.nunito(color: colorScheme.onSurfaceVariant),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                    onTap: () => _showEditStatusDialog(statusMessage),
                  ),
                  const Divider(height: 1, indent: 60),
                  SwitchListTile(
                    secondary: CircleAvatar(
                      backgroundColor: (isOnline ? Colors.green : Colors.grey).withValues(alpha: 0.12),
                      child: Icon(Icons.wifi_rounded, color: isOnline ? Colors.green : Colors.grey),
                    ),
                    title: Text('Hiển thị Online', style: GoogleFonts.nunito(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      isOnline ? 'Mọi người có thể thấy bạn' : 'Đang ẩn danh',
                      style: GoogleFonts.nunito(color: colorScheme.onSurfaceVariant, fontSize: 12),
                    ),
                    value: isOnline,
                    activeThumbColor: Colors.green,
                    onChanged: _toggleOnlineStatus,
                  ),
                  const Divider(height: 1, indent: 60),
                  SwitchListTile(
                    secondary: CircleAvatar(
                      backgroundColor: Colors.indigo.withValues(alpha: 0.12),
                      child: const Icon(Icons.dark_mode_rounded, color: Colors.indigo),
                    ),
                    title: Text('Giao diện tối', style: GoogleFonts.nunito(fontWeight: FontWeight.bold)),
                    value: ref.watch(themeProvider) == ThemeMode.dark,
                    activeThumbColor: Colors.indigo,
                    onChanged: (_) => ref.read(themeProvider.notifier).toggleTheme(),
                  ),
                  const Divider(height: 1, indent: 60),
                  if (isEmailProvider) ...[
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.orange.withValues(alpha: 0.12),
                        child: const Icon(Icons.password_rounded, color: Colors.orange),
                      ),
                      title: Text('Đổi mật khẩu', style: GoogleFonts.nunito(fontWeight: FontWeight.bold)),
                      trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                      onTap: _showChangePasswordDialog,
                    ),
                    const Divider(height: 1, indent: 60),
                  ],
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.purple.withValues(alpha: 0.12),
                      child: const Icon(Icons.fingerprint_rounded, color: Colors.purple),
                    ),
                    title: Text('UID của bạn', style: GoogleFonts.nunito(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      user.uid,
                      style: GoogleFonts.nunito(fontSize: 12, color: colorScheme.onSurfaceVariant),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.copy_rounded, color: Colors.grey),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: user.uid));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Đã copy UID!')),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            const Gap(32),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => ref.read(authRepositoryProvider).signOut(),
                icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
                label: Text(
                  'ĐĂNG XUẤT',
                  style: GoogleFonts.nunito(color: Colors.redAccent, fontWeight: FontWeight.bold),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  side: const BorderSide(color: Colors.redAccent),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
