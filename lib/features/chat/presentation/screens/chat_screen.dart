import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart' as cloud_firestore;
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../../../features/auth/data/user_repository.dart';
import '../../data/chat_repository.dart';
import '../../domain/models/message_model.dart';
import '../widgets/audio_bubble.dart';
import 'call_screen.dart';
import 'chat_settings_screen.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final String receiverId;
  final String receiverName;
  final String receiverAvatar;
  final bool isGroup;

  const ChatScreen({
    super.key,
    required this.receiverId,
    required this.receiverName,
    required this.receiverAvatar,
    this.isGroup = false,
  });

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late final ChatRepository _chatRepository;
  late final String _currentUserId;

  bool _isUploadingMedia = false;
  bool _isTyping = false;
  Message? _replyingTo;
  Message? _editingMessage;

  final AudioRecorder _audioRecorder = AudioRecorder();
  bool _isRecording = false;

  final Map<String, GlobalKey> _messageKeys = {};
  final Set<String> _markedReadIds = {};
  String? _highlightedMessageId;

  final List<String> _emojis = ['👍', '❤️', '😂', '😮', '😢', '😡'];

  String _initialChar(String value) {
    final trimmed = value.trim();
    return trimmed.isNotEmpty ? trimmed[0].toUpperCase() : '?';
  }

  String _previewText(Message msg) {
    if (msg.isDeleted) return '🚫 Tin nhắn đã bị thu hồi';
    if (msg.type == MessageType.image) return '📸 Hình ảnh';
    if (msg.type == MessageType.audio) return '🎤 Tin nhắn thoại';
    if (msg.type == MessageType.file) return '📁 Tệp tin';
    return msg.text;
  }

  void _showForwardSheet(Message messageToForward) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return Consumer(
          builder: (sheetContext, ref, _) {
            final chatRoomsAsync = ref.watch(userChatRoomsProvider);
            final allUsers = ref.watch(allUsersStreamProvider).valueOrNull ?? [];
            final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
            final colorScheme = Theme.of(sheetContext).colorScheme;

            return Container(
              padding: const EdgeInsets.all(20),
              height: MediaQuery.of(sheetContext).size.height * 0.6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Chuyển tiếp đến...',
                    style: GoogleFonts.nunito(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const Gap(16),
                  Expanded(
                    child: chatRoomsAsync.when(
                      loading: () => const Center(child: CircularProgressIndicator()),
                      error: (e, st) => const Center(child: Text('Lỗi tải danh sách')),
                      data: (rooms) {
                        if (rooms.isEmpty) {
                          return const Center(child: Text('Không có cuộc trò chuyện nào.'));
                        }
                        return ListView.builder(
                          itemCount: rooms.length,
                          itemBuilder: (itemContext, index) {
                            final room = rooms[index];
                            final isGroup = room['isGroup'] == true;

                            String title;
                            String avatarUrl = '';
                            String targetId;

                            if (isGroup) {
                              title = (room['groupName'] ?? 'Nhóm').toString();
                              avatarUrl = (room['groupAvatar'] ?? '').toString();
                              targetId = (room['roomId'] ?? '').toString();
                            } else {
                              final members = List<String>.from(room['users'] ?? []);
                              targetId = members.firstWhere(
                                (id) => id != currentUserId,
                                orElse: () => '',
                              );
                              final other = allUsers.firstWhere(
                                (u) => u['uid'] == targetId,
                                orElse: () => <String, dynamic>{},
                              );
                              title = (other['name'] ?? 'Người dùng').toString();
                              avatarUrl = (other['avatar'] ?? '').toString();
                            }

                            if (targetId.isEmpty) return const SizedBox.shrink();

                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: colorScheme.primary.withValues(alpha: 0.2),
                                backgroundImage:
                                    avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                                child: avatarUrl.isEmpty
                                    ? (isGroup
                                        ? Icon(Icons.group, color: colorScheme.primary)
                                        : Text(_initialChar(title)))
                                    : null,
                              ),
                              title: Text(title, style: GoogleFonts.nunito(fontWeight: FontWeight.bold)),
                              subtitle: Text(
                                isGroup ? 'Nhóm chat' : 'Trò chuyện 1-1',
                                style: GoogleFonts.nunito(
                                  fontSize: 12,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              trailing: Icon(Icons.send_rounded, color: colorScheme.primary),
                              onTap: () async {
                                Navigator.pop(sheetContext);
                                await _chatRepository.sendMessage(
                                  currentUserId: currentUserId,
                                  receiverId: targetId,
                                  text: messageToForward.text,
                                  type: messageToForward.type,
                                  mediaUrl: messageToForward.mediaUrl,
                                  isGroup: isGroup,
                                );
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Đã chuyển tiếp tới $title!')),
                                );
                              },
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

  void _scrollToMessage(String messageId) {
    final key = _messageKeys[messageId];
    if (key != null && key.currentContext != null) {
      Scrollable.ensureVisible(
        key.currentContext!,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
        alignment: 0.5,
      );
      setState(() => _highlightedMessageId = messageId);
      Future.delayed(const Duration(milliseconds: 1500), () {
        if (mounted) setState(() => _highlightedMessageId = null);
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tin nhắn ở quá xa, không thể cuộn tới!')),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _chatRepository = ref.read(chatRepositoryProvider);
    _currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

    _messageController.addListener(() {
      final text = _messageController.text;
      if (text.isNotEmpty && !_isTyping) {
        _isTyping = true;
        _updateTypingStatus(true);
      } else if (text.isEmpty && _isTyping) {
        _isTyping = false;
        _updateTypingStatus(false);
      }
    });
  }

  @override
  void dispose() {
    if (_isTyping) {
      _chatRepository.setTypingStatus(
        _currentUserId,
        widget.receiverId,
        false,
        widget.isGroup,
      );
    }
    _messageController.dispose();
    _scrollController.dispose();
    _audioRecorder.dispose();
    super.dispose();
  }

  Future<void> _startRecording() async {
    try {
      if (await _audioRecorder.hasPermission()) {
        final dir = await getTemporaryDirectory();
        final path = '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
        await _audioRecorder.start(const RecordConfig(), path: path);
        if (mounted) {
          setState(() => _isRecording = true);
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vui lòng cấp quyền Micro để gửi tin nhắn thoại!')),
        );
      }
    } catch (e) {
      debugPrint('Error starting record: $e');
    }
  }

  Future<void> _stopRecording() async {
    if (!_isRecording) return;
    try {
      final path = await _audioRecorder.stop();
      if (mounted) {
        setState(() => _isRecording = false);
      }
      if (path != null && path.isNotEmpty) {
        await _uploadVoice(path);
      }
    } catch (e) {
      if (mounted) setState(() => _isRecording = false);
      debugPrint('Error stopping record: $e');
    }
  }

  Future<void> _uploadVoice(String path) async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) return;

    if (mounted) setState(() => _isUploadingMedia = true);
    final file = File(path);

    try {
      final fileName = path.split(Platform.pathSeparator).last;
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(file.path, filename: fileName),
        'upload_preset': dotenv.env['CLOUDINARY_UPLOAD_PRESET'] ?? '',
      });

      final dio = Dio();
      final response = await dio.post(
        'https://api.cloudinary.com/v1_1/${dotenv.env['CLOUDINARY_CLOUD_NAME']}/video/upload',
        data: formData,
      );

      if (response.statusCode == 200) {
        final String mediaUrl = response.data['secure_url'];

        await _chatRepository.sendMessage(
          currentUserId: currentUserId,
          receiverId: widget.receiverId,
          text: 'Tin nhắn thoại',
          type: MessageType.audio,
          mediaUrl: mediaUrl,
          isGroup: widget.isGroup,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lỗi tải đoạn ghi âm lên!')),
        );
      }
    } finally {
      try {
        if (await file.exists()) await file.delete();
      } catch (_) {}
      if (mounted) setState(() => _isUploadingMedia = false);
    }
  }

  void _updateTypingStatus(bool isTyping) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? _currentUserId;
    if (uid.isEmpty) return;
    _chatRepository.setTypingStatus(uid, widget.receiverId, isTyping, widget.isGroup);
  }

  void _sendMessage() {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (currentUserId.isEmpty) return;

    final bool wasEditing = _editingMessage != null;

    if (wasEditing) {
      _chatRepository.editMessage(
        currentUserId,
        widget.receiverId,
        _editingMessage!.id,
        text,
        widget.isGroup,
      );
      setState(() => _editingMessage = null);
    } else {
      _chatRepository.sendMessage(
        currentUserId: currentUserId,
        receiverId: widget.receiverId,
        text: text,
        type: MessageType.text,
        replyToId: _replyingTo?.id,
        isGroup: widget.isGroup,
      );
    }

    _messageController.clear();
    setState(() => _replyingTo = null);

    if (_scrollController.hasClients && !wasEditing) {
      _scrollController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _pickAndUploadImage() async {
    final pickedFile = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 50,
    );
    if (pickedFile == null) return;
    if (mounted) setState(() => _isUploadingMedia = true);

    try {
      final dio = Dio();
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(File(pickedFile.path).path),
        'upload_preset': dotenv.env['CLOUDINARY_UPLOAD_PRESET'] ?? '',
        'folder': 'teamsync_chat_media',
      });

      final response = await dio.post(
        'https://api.cloudinary.com/v1_1/${dotenv.env['CLOUDINARY_CLOUD_NAME']}/image/upload',
        data: formData,
      );
      await _chatRepository.sendMessage(
        currentUserId: FirebaseAuth.instance.currentUser?.uid ?? '',
        receiverId: widget.receiverId,
        text: 'Đã gửi một ảnh',
        type: MessageType.image,
        mediaUrl: response.data['secure_url'],
        isGroup: widget.isGroup,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi ảnh: $e')));
      }
    } finally {
      if (mounted) setState(() => _isUploadingMedia = false);
    }
  }

  void _showMessageMenu(Message message, bool isMe) {
    if (message.isDeleted) return;

    final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
    final colorScheme = Theme.of(context).colorScheme;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1. THANH REACTION EMOJI
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: _emojis
                      .map(
                        (emoji) => GestureDetector(
                          onTap: () {
                            Navigator.pop(sheetContext);
                            if (message.reactions[currentUserId] == emoji) {
                              _chatRepository.removeReaction(
                                currentUserId,
                                widget.receiverId,
                                message.id,
                                widget.isGroup,
                              );
                            } else {
                              _chatRepository.reactToMessage(
                                currentUserId,
                                widget.receiverId,
                                message.id,
                                emoji,
                                widget.isGroup,
                              );
                            }
                          },
                          child: Text(emoji, style: const TextStyle(fontSize: 28)),
                        ),
                      )
                      .toList(),
                ),
              ),
              const Gap(16),

              // 2. TRẢ LỜI
              ListTile(
                leading: const Icon(Icons.reply_rounded, color: Colors.blue),
                title: const Text('Trả lời', style: TextStyle(fontWeight: FontWeight.bold)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  setState(() {
                    _replyingTo = message;
                    _editingMessage = null;
                  });
                },
              ),

              // 2.5 CHUYỂN TIẾP (FORWARD)
              ListTile(
                leading: const Icon(Icons.shortcut_rounded, color: Colors.green),
                title: const Text('Chuyển tiếp', style: TextStyle(fontWeight: FontWeight.bold)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _showForwardSheet(message);
                },
              ),

              // 3. CHỈNH SỬA (Chỉ áp dụng cho text của mình)
              if (isMe && message.type == MessageType.text)
                ListTile(
                  leading: const Icon(Icons.edit_rounded),
                  title: const Text('Chỉnh sửa', style: TextStyle(fontWeight: FontWeight.bold)),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    setState(() {
                      _editingMessage = message;
                      _replyingTo = null;
                      _messageController.text = message.text;
                    });
                  },
                ),

              // 4. GHIM TIN NHẮN
              ListTile(
                leading: Icon(
                  message.isPinned ? Icons.push_pin_outlined : Icons.push_pin_rounded,
                  color: Colors.orange,
                ),
                title: Text(
                  message.isPinned ? 'Bỏ ghim tin nhắn' : 'Ghim tin nhắn',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _chatRepository.togglePinMessage(
                    currentUserId,
                    widget.receiverId,
                    message.id,
                    widget.isGroup,
                    !message.isPinned,
                  );
                },
              ),

              // 5. THU HỒI
              if (isMe)
                ListTile(
                  leading: const Icon(Icons.delete_sweep_rounded, color: Colors.red),
                  title: const Text(
                    'Thu hồi tin nhắn',
                    style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _chatRepository.recallMessage(
                      currentUserId,
                      widget.receiverId,
                      message.id,
                      widget.isGroup,
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _openFullImage(String imageUrl) {
    if (imageUrl.isEmpty) return;
    showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.black87,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          alignment: Alignment.center,
          children: [
            InteractiveViewer(
              child: Image.network(
                imageUrl,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Icon(
                  Icons.broken_image_rounded,
                  color: Colors.white54,
                  size: 64,
                ),
              ),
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
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final currentUser = FirebaseAuth.instance.currentUser;
    final currentUserId = currentUser?.uid ?? '';

    final combinedId = widget.isGroup ? 'group_${widget.receiverId}' : 'single_${widget.receiverId}';
    final messagesAsync = ref.watch(chatStreamProvider(combinedId));
    final roomDataAsync = ref.watch(chatRoomStreamProvider(combinedId));
    final allUsersAsync = ref.watch(allUsersStreamProvider);
    final allUsers = allUsersAsync.valueOrNull ?? [];

    final roomData = roomDataAsync.valueOrNull;

    bool isReceiverTyping = false;
    if (roomData != null && roomData['typing'] != null) {
      final typingList = List<String>.from(roomData['typing']);
      if (typingList.any((uid) => uid != currentUserId)) isReceiverTyping = true;
    }

    Map<String, dynamic>? otherUser;
    if (!widget.isGroup) {
      for (final u in allUsers) {
        if (u['uid'] == widget.receiverId) {
          otherUser = u;
          break;
        }
      }
    }

    // Cập nhật realtime tên & avatar nhóm (hoặc đối phương)
    final String displayHeaderName = widget.isGroup
        ? ((roomData?['groupName'] as String?)?.isNotEmpty == true
            ? roomData!['groupName'] as String
            : widget.receiverName)
        : ((otherUser?['name'] as String?)?.isNotEmpty == true
            ? otherUser!['name'] as String
            : widget.receiverName);

    final String displayHeaderAvatar = widget.isGroup
        ? ((roomData?['groupAvatar'] as String?) ?? widget.receiverAvatar)
        : ((otherUser?['avatar'] as String?) ?? widget.receiverAvatar);

    String statusText = '';
    if (isReceiverTyping) {
      statusText = 'Đang gõ...';
    } else if (!widget.isGroup && otherUser != null) {
      if (otherUser['isOnline'] == true) {
        statusText = 'Đang trực tuyến';
      } else {
        final rawLastSeen = otherUser['lastSeen'] ?? otherUser['lastActive'];
        if (rawLastSeen is cloud_firestore.Timestamp) {
          final lastActive = rawLastSeen.toDate();
          final diff = DateTime.now().difference(lastActive);
          if (diff.inMinutes < 1) {
            statusText = 'Vừa mới hoạt động';
          } else if (diff.inMinutes < 60) {
            statusText = 'Hoạt động ${diff.inMinutes} phút trước';
          } else if (diff.inHours < 24) {
            statusText = 'Hoạt động ${diff.inHours} giờ trước';
          } else {
            statusText = 'Hoạt động ${diff.inDays} ngày trước';
          }
        }
      }
    }

    final callRoomId = _chatRepository.getChatRoomId(
      currentUserId,
      widget.receiverId,
      widget.isGroup,
    );

    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        backgroundColor: colorScheme.surface,
        elevation: 1,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: colorScheme.onSurface),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Stack(
              children: [
                CircleAvatar(
                  backgroundColor: colorScheme.primary.withValues(alpha: 0.2),
                  backgroundImage:
                      displayHeaderAvatar.isNotEmpty ? NetworkImage(displayHeaderAvatar) : null,
                  child: displayHeaderAvatar.isEmpty
                      ? (widget.isGroup
                          ? Icon(Icons.group, color: colorScheme.primary)
                          : Text(_initialChar(displayHeaderName)))
                      : null,
                ),
                if (!widget.isGroup && otherUser?['isOnline'] == true)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: Colors.green,
                        shape: BoxShape.circle,
                        border: Border.all(color: colorScheme.surface, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
            const Gap(12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayHeaderName,
                    style: GoogleFonts.nunito(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (statusText.isNotEmpty)
                    Text(
                      statusText,
                      style: GoogleFonts.nunito(
                        color: isReceiverTyping ? colorScheme.primary : colorScheme.onSurfaceVariant,
                        fontSize: 12,
                        fontWeight: isReceiverTyping ? FontWeight.w600 : FontWeight.normal,
                        fontStyle: isReceiverTyping ? FontStyle.italic : FontStyle.normal,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.call_rounded, color: Colors.blue, size: 24),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => CallScreen(
                    callID: callRoomId,
                    isVideoCall: false,
                    isGroup: widget.isGroup,
                  ),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.videocam_rounded, color: Colors.green, size: 24),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => CallScreen(
                    callID: callRoomId,
                    isVideoCall: true,
                    isGroup: widget.isGroup,
                  ),
                ),
              );
            },
          ),
          IconButton(
            icon: Icon(Icons.info_outline_rounded, color: colorScheme.onSurface, size: 24),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ChatSettingsScreen(
                    targetId: widget.receiverId,
                    isGroup: widget.isGroup,
                  ),
                ),
              );
            },
          ),
          const Gap(8),
        ],
      ),
      body: messagesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => const Center(child: Text('Lỗi tải tin nhắn')),
        data: (messages) {
          final pinnedMessages = messages.where((m) => m.isPinned && !m.isDeleted).toList();

          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
            child: Column(
              children: [
                if (pinnedMessages.isNotEmpty)
                  GestureDetector(
                    onTap: () => _scrollToMessage(pinnedMessages.first.id),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.14),
                        border: Border(
                          bottom: BorderSide(color: Colors.orange.withValues(alpha: 0.35)),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.push_pin_rounded, color: Colors.orange.shade700, size: 20),
                          const Gap(12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Tin nhắn đã ghim',
                                  style: GoogleFonts.nunito(
                                    color: Colors.orange.shade800,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  _previewText(pinnedMessages.first),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.nunito(
                                    color: colorScheme.onSurface,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                Expanded(
                  child: ListView.builder(
                    reverse: true,
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final message = messages[index];
                      final isMe = message.senderId == currentUserId;

                      if (!isMe &&
                          !message.readBy.contains(currentUserId) &&
                          !_markedReadIds.contains(message.id)) {
                        _markedReadIds.add(message.id);
                        Future.microtask(
                          () => _chatRepository.markAsRead(
                            currentUserId,
                            widget.receiverId,
                            message.id,
                            widget.isGroup,
                          ),
                        );
                      }

                      Message? repliedMsg;
                      if (message.replyToId != null) {
                        repliedMsg = messages.where((m) => m.id == message.replyToId).firstOrNull;
                      }

                      final isLastMessage = index == 0;
                      _messageKeys.putIfAbsent(message.id, () => GlobalKey());

                      String senderName = isMe ? 'Tôi' : displayHeaderName;
                      String senderAvatar =
                          isMe ? (currentUser?.photoURL ?? '') : displayHeaderAvatar;

                      if (!isMe && widget.isGroup) {
                        final senderInfo = allUsers.firstWhere(
                          (u) => u['uid'] == message.senderId,
                          orElse: () => <String, dynamic>{},
                        );
                        senderName = (senderInfo['name'] ?? 'Thành viên').toString();
                        senderAvatar = (senderInfo['avatar'] ?? '').toString();
                      }

                      return AnimatedContainer(
                        key: _messageKeys[message.id],
                        duration: const Duration(milliseconds: 500),
                        color: _highlightedMessageId == message.id
                            ? colorScheme.primary.withValues(alpha: 0.2)
                            : Colors.transparent,
                        child: GestureDetector(
                          onLongPress: () => _showMessageMenu(message, isMe),
                          child: Dismissible(
                            key: ValueKey(message.id),
                            direction: DismissDirection.startToEnd,
                            confirmDismiss: (direction) async {
                              if (message.isDeleted) return false;
                              setState(() {
                                _replyingTo = message;
                                _editingMessage = null;
                              });
                              return false;
                            },
                            background: Container(
                              alignment: Alignment.centerLeft,
                              padding: const EdgeInsets.only(left: 20),
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: colorScheme.primary.withValues(alpha: 0.2),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(Icons.reply_rounded, color: colorScheme.primary),
                              ),
                            ),
                            child: ChatBubble(
                              message: message,
                              isMe: isMe,
                              avatarUrl: senderAvatar,
                              senderName: senderName,
                              receiverName: displayHeaderName,
                              isSeen: widget.isGroup
                                  ? (message.readBy.length > 1)
                                  : (isMe && message.readBy.contains(widget.receiverId)),
                              showSeenStatus: isLastMessage && isMe,
                              repliedMessage: repliedMsg,
                              onReplyTap: () {
                                if (message.replyToId != null) {
                                  _scrollToMessage(message.replyToId!);
                                }
                              },
                              onImageTap: () {
                                if (message.mediaUrl != null) {
                                  _openFullImage(message.mediaUrl!);
                                }
                              },
                              onSeenTap: () {
                                if (!widget.isGroup) return;
                                final readUsers = allUsers
                                    .where((u) =>
                                        message.readBy.contains(u['uid']) &&
                                        u['uid'] != currentUserId)
                                    .toList();

                                showModalBottomSheet(
                                  context: context,
                                  shape: const RoundedRectangleBorder(
                                    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                                  ),
                                  builder: (sheetContext) {
                                    return Container(
                                      padding: const EdgeInsets.symmetric(vertical: 20),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'Đã xem bởi',
                                            style: GoogleFonts.nunito(
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const Divider(),
                                          if (readUsers.isEmpty)
                                            Padding(
                                              padding: const EdgeInsets.all(20),
                                              child: Text(
                                                'Chưa có ai xem',
                                                style: GoogleFonts.nunito(
                                                  color: colorScheme.onSurfaceVariant,
                                                ),
                                              ),
                                            ),
                                          ...readUsers.map((u) {
                                            final uName = (u['name'] ?? 'Thành viên').toString();
                                            final uAvatar = (u['avatar'] ?? '').toString();
                                            return ListTile(
                                              leading: CircleAvatar(
                                                backgroundImage: uAvatar.isNotEmpty
                                                    ? NetworkImage(uAvatar)
                                                    : null,
                                                child: uAvatar.isEmpty
                                                    ? Text(_initialChar(uName))
                                                    : null,
                                              ),
                                              title: Text(
                                                uName,
                                                style: GoogleFonts.nunito(fontWeight: FontWeight.w600),
                                              ),
                                            );
                                          }),
                                        ],
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                _buildMessageInput(colorScheme, displayHeaderName),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildMessageInput(ColorScheme colorScheme, String displayHeaderName) {
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_replyingTo != null || _editingMessage != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  border: Border(
                    left: BorderSide(
                      color: _editingMessage != null ? Colors.orange : colorScheme.primary,
                      width: 4,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _editingMessage != null ? Icons.edit_rounded : Icons.reply_rounded,
                      color: _editingMessage != null ? Colors.orange : colorScheme.primary,
                      size: 20,
                    ),
                    const Gap(12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _editingMessage != null
                                ? 'Đang chỉnh sửa tin nhắn'
                                : (_replyingTo!.senderId == FirebaseAuth.instance.currentUser?.uid
                                    ? 'Đang trả lời chính mình'
                                    : 'Đang trả lời ${widget.isGroup ? "thành viên" : displayHeaderName}'),
                            style: GoogleFonts.nunito(
                              fontWeight: FontWeight.bold,
                              color: _editingMessage != null ? Colors.orange : colorScheme.primary,
                              fontSize: 12,
                            ),
                          ),
                          const Gap(4),
                          Text(
                            _editingMessage != null
                                ? _editingMessage!.text
                                : _previewText(_replyingTo!),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.nunito(
                              color: colorScheme.onSurfaceVariant,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: colorScheme.onSurfaceVariant, size: 20),
                      onPressed: () => setState(() {
                        _replyingTo = null;
                        _editingMessage = null;
                        _messageController.clear();
                      }),
                    ),
                  ],
                ),
              ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  if (_editingMessage == null)
                    IconButton(
                      icon: _isUploadingMedia
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(Icons.image_rounded, color: colorScheme.primary),
                      onPressed: _isUploadingMedia ? null : _pickAndUploadImage,
                    ),
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: _isRecording ? 'Đang ghi âm...' : 'Nhập tin nhắn...',
                        filled: true,
                        fillColor: _isRecording
                            ? Colors.red.withValues(alpha: 0.12)
                            : colorScheme.surfaceContainerHighest,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(30),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      ),
                    ),
                  ),
                  if (_messageController.text.trim().isNotEmpty || _editingMessage != null)
                    IconButton(
                      icon: Icon(
                        _editingMessage != null ? Icons.check_circle_rounded : Icons.send_rounded,
                        color: _editingMessage != null ? Colors.orange : colorScheme.primary,
                      ),
                      onPressed: _sendMessage,
                    )
                  else
                    GestureDetector(
                      onLongPress: _startRecording,
                      onLongPressUp: _stopRecording,
                      child: Container(
                        margin: const EdgeInsets.only(left: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _isRecording ? Colors.red : colorScheme.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.mic, color: colorScheme.onPrimary, size: 24),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ChatBubble extends StatelessWidget {
  final Message message;
  final bool isMe;
  final String avatarUrl;
  final String senderName;
  final String receiverName;
  final bool isSeen;
  final bool showSeenStatus;
  final Message? repliedMessage;
  final VoidCallback? onReplyTap;
  final VoidCallback? onSeenTap;
  final VoidCallback? onImageTap;

  const ChatBubble({
    super.key,
    required this.message,
    required this.isMe,
    required this.avatarUrl,
    required this.senderName,
    required this.receiverName,
    required this.isSeen,
    required this.showSeenStatus,
    this.repliedMessage,
    this.onReplyTap,
    this.onSeenTap,
    this.onImageTap,
  });

  String _replyPreviewText(Message msg) {
    if (msg.isDeleted) return '🚫 Tin nhắn đã bị thu hồi';
    if (msg.type == MessageType.image) return '📸 Hình ảnh';
    if (msg.type == MessageType.audio) return '🎤 Tin nhắn thoại';
    return msg.text;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final timeString =
        "${message.createdAt.hour.toString().padLeft(2, '0')}:${message.createdAt.minute.toString().padLeft(2, '0')}";

    if (message.isDeleted) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Align(
          alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Text(
              '🚫 Tin nhắn đã bị thu hồi',
              style: GoogleFonts.nunito(
                color: colorScheme.onSurfaceVariant,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ),
      );
    }

    final Map<String, int> reactionCounts = {};
    for (final emoji in message.reactions.values) {
      reactionCounts[emoji] = (reactionCounts[emoji] ?? 0) + 1;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) _buildAvatar(colorScheme),
          if (!isMe) const Gap(8),
          Flexible(
            child: Column(
              crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text(
                    senderName,
                    style: GoogleFonts.nunito(
                      fontSize: 12,
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                if (repliedMessage != null)
                  GestureDetector(
                    onTap: onReplyTap,
                    child: Column(
                      crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4, right: 4, left: 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.reply_rounded,
                                size: 14,
                                color: colorScheme.onSurfaceVariant,
                              ),
                              const Gap(4),
                              Text(
                                isMe
                                    ? 'Bạn đã trả lời ${repliedMessage!.senderId == message.senderId ? "chính mình" : receiverName}'
                                    : '$senderName đã trả lời',
                                style: GoogleFonts.nunito(
                                  fontSize: 12,
                                  color: colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          margin: const EdgeInsets.only(bottom: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: isMe
                                ? colorScheme.primary.withValues(alpha: 0.15)
                                : colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            _replyPreviewText(repliedMessage!),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.nunito(
                              fontSize: 14,
                              color: colorScheme.onSurface,
                              fontStyle:
                                  repliedMessage!.isDeleted ? FontStyle.italic : FontStyle.normal,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      padding: message.type == MessageType.image || message.type == MessageType.audio
                          ? EdgeInsets.zero
                          : const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: message.type == MessageType.image || message.type == MessageType.audio
                            ? Colors.transparent
                            : (isMe ? colorScheme.primary : colorScheme.surface),
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(20),
                          topRight: const Radius.circular(20),
                          bottomLeft: isMe ? const Radius.circular(20) : const Radius.circular(4),
                          bottomRight: isMe ? const Radius.circular(4) : const Radius.circular(20),
                        ),
                        boxShadow:
                            message.type == MessageType.image || message.type == MessageType.audio
                                ? []
                                : [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.05),
                                      blurRadius: 5,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                      ),
                      child: message.type == MessageType.audio
                          ? AudioBubble(audioUrl: message.mediaUrl ?? '', isMe: isMe)
                          : message.type == MessageType.image
                              ? GestureDetector(
                                  onTap: onImageTap,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: Image.network(
                                      message.mediaUrl ?? '',
                                      width: 220,
                                      fit: BoxFit.cover,
                                      loadingBuilder: (context, child, progress) {
                                        if (progress == null) return child;
                                        return Container(
                                          width: 220,
                                          height: 150,
                                          color: colorScheme.surfaceContainerHighest,
                                          child: const Center(child: CircularProgressIndicator()),
                                        );
                                      },
                                      errorBuilder: (_, _, _) => Container(
                                        width: 220,
                                        height: 120,
                                        color: colorScheme.surfaceContainerHighest,
                                        child: Icon(
                                          Icons.broken_image_rounded,
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                              : Text(
                                  message.text,
                                  style: GoogleFonts.nunito(
                                    color: isMe ? colorScheme.onPrimary : colorScheme.onSurface,
                                    fontSize: 16,
                                  ),
                                ),
                    ),

                    if (reactionCounts.isNotEmpty)
                      Positioned(
                        bottom: -10,
                        right: isMe ? 10 : null,
                        left: isMe ? null : 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: colorScheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black12,
                                blurRadius: 4,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: reactionCounts.entries.map((e) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 2),
                                child: Text(
                                  '${e.key}${e.value > 1 ? " ${e.value}" : ""}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                  ],
                ),

                if (reactionCounts.isNotEmpty) const Gap(12),

                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 4, right: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        timeString,
                        style: GoogleFonts.nunito(
                          fontSize: 10,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (message.isEdited) ...[
                        const Gap(4),
                        Text(
                          '(đã chỉnh sửa)',
                          style: GoogleFonts.nunito(
                            fontSize: 10,
                            color: colorScheme.onSurfaceVariant,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                      if (showSeenStatus) ...[
                        const Gap(6),
                        GestureDetector(
                          onTap: isSeen ? onSeenTap : null,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isSeen ? Icons.done_all_rounded : Icons.check_circle_outline_rounded,
                                size: 14,
                                color: isSeen ? colorScheme.primary : colorScheme.onSurfaceVariant,
                              ),
                              const Gap(2),
                              Text(
                                isSeen ? 'Đã xem' : 'Đã gửi',
                                style: GoogleFonts.nunito(
                                  fontSize: 10,
                                  color: isSeen ? colorScheme.primary : colorScheme.onSurfaceVariant,
                                  decoration:
                                      isSeen ? TextDecoration.underline : TextDecoration.none,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (isMe) const Gap(8),
          if (isMe) _buildAvatar(colorScheme),
        ],
      ),
    );
  }

  Widget _buildAvatar(ColorScheme colorScheme) {
    final initial = senderName.trim().isNotEmpty ? senderName.trim()[0].toUpperCase() : '?';
    return CircleAvatar(
      radius: 16,
      backgroundColor: colorScheme.primary.withValues(alpha: 0.2),
      backgroundImage: avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
      child: avatarUrl.isEmpty
          ? Text(
              initial,
              style: GoogleFonts.nunito(
                fontSize: 14,
                color: colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            )
          : null,
    );
  }
}
