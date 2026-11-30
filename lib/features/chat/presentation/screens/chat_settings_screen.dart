import 'dart:io';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../features/auth/data/user_repository.dart';
import '../../data/chat_repository.dart';
import '../../domain/models/message_model.dart';

class ChatSettingsScreen extends ConsumerStatefulWidget {
  final String targetId;
  final bool isGroup;

  const ChatSettingsScreen({
    super.key,
    required this.targetId,
    required this.isGroup,
  });

  @override
  ConsumerState<ChatSettingsScreen> createState() => _ChatSettingsScreenState();
}

class _ChatSettingsScreenState extends ConsumerState<ChatSettingsScreen> {
  bool _isUploadingAvatar = false;

  String _initialChar(String value) {
    final trimmed = value.trim();
    return trimmed.isNotEmpty ? trimmed[0].toUpperCase() : '?';
  }

  Future<void> _showEditNameDialog(String currentName) async {
    final controller = TextEditingController(text: currentName);
    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Đổi tên nhóm', style: GoogleFonts.nunito(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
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
      await ref.read(chatRepositoryProvider).updateGroupName(widget.targetId, newName);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã đổi tên nhóm!')),
        );
      }
    }
  }

  Future<void> _updateGroupAvatar() async {
    final pickedFile = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 50,
    );
    if (pickedFile == null) return;
    if (mounted) setState(() => _isUploadingAvatar = true);

    try {
      final dio = Dio();
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(File(pickedFile.path).path),
        'upload_preset': dotenv.env['CLOUDINARY_UPLOAD_PRESET'] ?? '',
        'folder': 'teamsync_group_avatars',
      });
      final response = await dio.post(
        'https://api.cloudinary.com/v1_1/${dotenv.env['CLOUDINARY_CLOUD_NAME']}/image/upload',
        data: formData,
      );
      await ref
          .read(chatRepositoryProvider)
          .updateGroupAvatar(widget.targetId, response.data['secure_url']);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã cập nhật ảnh nhóm!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi tải ảnh: $e')));
      }
    } finally {
      if (mounted) setState(() => _isUploadingAvatar = false);
    }
  }

  void _leaveGroup() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rời khỏi nhóm?'),
        content: const Text('Bạn sẽ không thể xem hoặc gửi tin nhắn vào nhóm này nữa.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('HỦY', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(dialogContext);
              final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
              await ref.read(chatRepositoryProvider).leaveGroup(widget.targetId, currentUserId);
              if (!mounted) return;
              final nav = Navigator.of(context);
              nav.pop();
              if (nav.canPop()) nav.pop();
            },
            child: const Text('RỜI NHÓM', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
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
                    'Thêm thành viên',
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
                          return const Center(child: Text('Mọi người đều đã ở trong nhóm!'));
                        }

                        return ListView.builder(
                          itemCount: availableUsers.length,
                          itemBuilder: (itemContext, index) {
                            final user = availableUsers[index];
                            final name = (user['name'] ?? 'Ẩn danh').toString();
                            final avatar = (user['avatar'] ?? '').toString();
                            final uid = (user['uid'] ?? '').toString();

                            return ListTile(
                              leading: CircleAvatar(
                                backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
                                child: avatar.isEmpty ? Text(_initialChar(name)) : null,
                              ),
                              title: Text(name),
                              trailing: ElevatedButton(
                                style: ElevatedButton.styleFrom(shape: const StadiumBorder()),
                                child: const Text('Thêm'),
                                onPressed: () async {
                                  Navigator.pop(sheetContext);
                                  await ref
                                      .read(chatRepositoryProvider)
                                      .addMembersToGroup(widget.targetId, [uid]);
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Đã thêm $name vào nhóm!')),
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

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
    final combinedId = widget.isGroup ? 'group_${widget.targetId}' : 'single_${widget.targetId}';

    final roomAsync = ref.watch(chatRoomStreamProvider(combinedId));
    final allUsersAsync = ref.watch(allUsersStreamProvider);
    final roomId = ref
        .read(chatRepositoryProvider)
        .getChatRoomId(currentUserId, widget.targetId, widget.isGroup);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: colorScheme.onSurface),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: roomAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => const Center(child: Text('Lỗi tải thông tin')),
        data: (room) {
          if (room == null) return const Center(child: Text('Phòng chat không tồn tại'));

          String name = '';
          String avatar = '';
          final List<String> memberIds = List<String>.from(room['users'] ?? []);
          final List<String> mutedBy = List<String>.from(room['mutedBy'] ?? []);
          final bool isMuted = mutedBy.contains(currentUserId);

          if (widget.isGroup) {
            name = (room['groupName'] ?? 'Nhóm').toString();
            avatar = (room['groupAvatar'] ?? '').toString();
          } else {
            final usersList = allUsersAsync.valueOrNull ?? [];
            final otherUid = memberIds.firstWhere((id) => id != currentUserId, orElse: () => '');
            final otherUser = usersList.firstWhere(
              (u) => u['uid'] == otherUid,
              orElse: () => <String, dynamic>{},
            );
            name = (otherUser['name'] ?? 'Ẩn danh').toString();
            avatar = (otherUser['avatar'] ?? '').toString();
          }

          return SingleChildScrollView(
            child: Column(
              children: [
                Center(
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      CircleAvatar(
                        radius: 50,
                        backgroundColor: colorScheme.primary.withValues(alpha: 0.2),
                        backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
                        child: _isUploadingAvatar
                            ? const CircularProgressIndicator(color: Colors.white)
                            : (avatar.isEmpty
                                ? Text(
                                    _initialChar(name),
                                    style: GoogleFonts.nunito(
                                      fontSize: 40,
                                      color: colorScheme.primary,
                                    ),
                                  )
                                : null),
                      ),
                      if (widget.isGroup)
                        GestureDetector(
                          onTap: _isUploadingAvatar ? null : _updateGroupAvatar,
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: colorScheme.primary,
                              shape: BoxShape.circle,
                              border: Border.all(color: colorScheme.surface, width: 2),
                            ),
                            child: Icon(
                              Icons.camera_alt_rounded,
                              color: colorScheme.onPrimary,
                              size: 16,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const Gap(16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      name,
                      style: GoogleFonts.nunito(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    if (widget.isGroup) ...[
                      const Gap(8),
                      GestureDetector(
                        onTap: () => _showEditNameDialog(name),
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
                  ],
                ),
                const Gap(32),

                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: colorScheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      SwitchListTile(
                        secondary: CircleAvatar(
                          backgroundColor: Colors.purple.withValues(alpha: 0.1),
                          child: const Icon(Icons.notifications_off_rounded, color: Colors.purple),
                        ),
                        title: Text(
                          'Tắt thông báo (Mute)',
                          style: GoogleFonts.nunito(fontWeight: FontWeight.bold),
                        ),
                        value: isMuted,
                        activeThumbColor: Colors.purple,
                        onChanged: (val) async {
                          await ref
                              .read(chatRepositoryProvider)
                              .toggleMuteRoom(roomId, currentUserId, val);
                        },
                      ),
                      const Divider(height: 1, indent: 60),
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.blue.withValues(alpha: 0.1),
                          child: const Icon(Icons.image_rounded, color: Colors.blue),
                        ),
                        title: Text(
                          'File phương tiện & Ảnh',
                          style: GoogleFonts.nunito(fontWeight: FontWeight.bold),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ChatMediaScreen(combinedId: combinedId),
                            ),
                          );
                        },
                      ),
                      const Divider(height: 1, indent: 60),
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.orange.withValues(alpha: 0.1),
                          child: const Icon(Icons.search_rounded, color: Colors.orange),
                        ),
                        title: Text(
                          'Tìm kiếm tin nhắn',
                          style: GoogleFonts.nunito(fontWeight: FontWeight.bold),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ChatSearchScreen(combinedId: combinedId),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const Gap(24),

                if (widget.isGroup) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${memberIds.length} Thành viên',
                          style: GoogleFonts.nunito(
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => _showAddMemberSheet(memberIds),
                          icon: const Icon(Icons.person_add_rounded, size: 18),
                          label: const Text('Thêm'),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 20),
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      borderRadius: BorderRadius.circular(20),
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
                        final groupMembers =
                            users.where((u) => memberIds.contains(u['uid'])).toList();
                        final isMeAdmin = room['adminId'] == currentUserId;

                        return Column(
                          children: groupMembers.map((user) {
                            final uid = (user['uid'] ?? '').toString();
                            final memberName = (user['name'] ?? 'Ẩn danh').toString();
                            final memberAvatar = (user['avatar'] ?? '').toString();
                            final isAdmin = uid == room['adminId'];
                            final isMe = uid == currentUserId;

                            return ListTile(
                              leading: CircleAvatar(
                                backgroundImage:
                                    memberAvatar.isNotEmpty ? NetworkImage(memberAvatar) : null,
                                child: memberAvatar.isEmpty ? Text(_initialChar(memberName)) : null,
                              ),
                              title: Text(
                                isMe ? '$memberName (Bạn)' : memberName,
                                style: GoogleFonts.nunito(fontWeight: FontWeight.bold),
                              ),
                              subtitle: isAdmin
                                  ? Text(
                                      'Quản trị viên',
                                      style: GoogleFonts.nunito(
                                        color: colorScheme.primary,
                                        fontSize: 12,
                                      ),
                                    )
                                  : null,
                              trailing: (isMeAdmin && !isMe)
                                  ? IconButton(
                                      icon: const Icon(
                                        Icons.person_remove_rounded,
                                        color: Colors.redAccent,
                                      ),
                                      onPressed: () async {
                                        await ref
                                            .read(chatRepositoryProvider)
                                            .kickMember(widget.targetId, uid);
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('Đã xóa $memberName khỏi nhóm')),
                                        );
                                      },
                                    )
                                  : null,
                            );
                          }).toList(),
                        );
                      },
                    ),
                  ),
                  const Gap(32),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 20),
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _leaveGroup,
                      icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
                      label: Text(
                        'RỜI KHỎI NHÓM NÀY',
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
                  const Gap(40),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

// =========================================================================
// MÀN HÌNH XEM TOÀN BỘ ẢNH TRONG CHAT (MEDIA GALLERY)
// =========================================================================
class ChatMediaScreen extends ConsumerWidget {
  final String combinedId;
  const ChatMediaScreen({super.key, required this.combinedId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final messagesAsync = ref.watch(chatMediaStreamProvider(combinedId));

    return Scaffold(
      appBar: AppBar(
        backgroundColor: colorScheme.surface,
        elevation: 1,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: colorScheme.onSurface),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Ảnh & File phương tiện',
          style: GoogleFonts.nunito(color: colorScheme.onSurface, fontWeight: FontWeight.bold),
        ),
      ),
      body: messagesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => const Center(child: Text('Lỗi tải dữ liệu')),
        data: (messages) {
          final imageMessages = messages
              .where((m) => m.type == MessageType.image && m.mediaUrl != null && !m.isDeleted)
              .toList();

          if (imageMessages.isEmpty) {
            return Center(
              child: Text(
                'Chưa có hình ảnh nào được gửi.',
                style: GoogleFonts.nunito(color: colorScheme.onSurfaceVariant, fontSize: 16),
              ),
            );
          }

          return GridView.builder(
            padding: const EdgeInsets.all(4),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 4,
              mainAxisSpacing: 4,
            ),
            itemCount: imageMessages.length,
            itemBuilder: (context, index) {
              final url = imageMessages[index].mediaUrl!;
              return GestureDetector(
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (dialogContext) => Dialog(
                      backgroundColor: Colors.black87,
                      insetPadding: EdgeInsets.zero,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          InteractiveViewer(
                            child: Image.network(url, fit: BoxFit.contain),
                          ),
                          Positioned(
                            top: 40,
                            right: 20,
                            child: IconButton(
                              icon: const Icon(Icons.close, color: Colors.white, size: 30),
                              onPressed: () => Navigator.pop(dialogContext),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Image.network(
                    url,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      color: colorScheme.surfaceContainerHighest,
                      child: const Icon(Icons.broken_image_rounded),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// =========================================================================
// MÀN HÌNH TÌM KIẾM TIN NHẮN BẰNG TEXT
// =========================================================================
class ChatSearchScreen extends ConsumerStatefulWidget {
  final String combinedId;

  const ChatSearchScreen({super.key, required this.combinedId});

  @override
  ConsumerState<ChatSearchScreen> createState() => _ChatSearchScreenState();
}

class _ChatSearchScreenState extends ConsumerState<ChatSearchScreen> {
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final messagesAsync = ref.watch(chatStreamProvider(widget.combinedId));
    final allUsers = ref.watch(allUsersStreamProvider).valueOrNull ?? [];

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
          decoration: InputDecoration(
            hintText: 'Nhập từ khóa...',
            border: InputBorder.none,
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                  )
                : null,
          ),
          onChanged: (val) => setState(() => _searchQuery = val.trim()),
        ),
      ),
      body: messagesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => const Center(child: Text('Lỗi tải dữ liệu')),
        data: (messages) {
          if (_searchQuery.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.search_rounded, size: 80, color: colorScheme.outlineVariant),
                  const Gap(16),
                  Text(
                    'Tìm kiếm nội dung tin nhắn',
                    style: GoogleFonts.nunito(color: colorScheme.onSurfaceVariant, fontSize: 16),
                  ),
                ],
              ),
            );
          }

          final filteredMessages = messages.where((m) {
            return m.type == MessageType.text &&
                !m.isDeleted &&
                m.text.toLowerCase().contains(_searchQuery.toLowerCase());
          }).toList();

          if (filteredMessages.isEmpty) {
            return Center(
              child: Text(
                'Không tìm thấy kết quả nào.',
                style: GoogleFonts.nunito(color: colorScheme.onSurfaceVariant, fontSize: 16),
              ),
            );
          }

          return ListView.builder(
            itemCount: filteredMessages.length,
            itemBuilder: (context, index) {
              final msg = filteredMessages[index];
              final timeString =
                  "${msg.createdAt.day}/${msg.createdAt.month} lúc ${msg.createdAt.hour.toString().padLeft(2, '0')}:${msg.createdAt.minute.toString().padLeft(2, '0')}";

              String senderName = 'Tôi';
              if (msg.senderId != FirebaseAuth.instance.currentUser?.uid) {
                final senderInfo = allUsers.firstWhere(
                  (u) => u['uid'] == msg.senderId,
                  orElse: () => <String, dynamic>{},
                );
                senderName = (senderInfo['name'] ?? 'Thành viên').toString();
              }

              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: ListTile(
                  title: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        senderName,
                        style: GoogleFonts.nunito(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: colorScheme.primary,
                        ),
                      ),
                      Text(
                        timeString,
                        style: GoogleFonts.nunito(
                          fontSize: 12,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      msg.text,
                      style: GoogleFonts.nunito(fontSize: 16, color: colorScheme.onSurface),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
