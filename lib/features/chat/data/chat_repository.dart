import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_controller.dart';
import '../domain/models/message_model.dart';

final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) => ChatRepository(firestore: FirebaseFirestore.instance),
);

final chatStreamProvider = StreamProvider.autoDispose.family<List<Message>, String>((ref, combinedId) {
  final currentUserId = ref.watch(authStateChangesProvider).valueOrNull?.uid ?? '';
  if (currentUserId.isEmpty) return Stream.value([]);
  final isGroup = combinedId.startsWith('group_');
  final targetId = combinedId.replaceFirst(RegExp(r'^(group_|single_)'), '');
  return ref.watch(chatRepositoryProvider).getMessages(currentUserId, targetId, isGroup);
});

final chatMediaStreamProvider = StreamProvider.autoDispose.family<List<Message>, String>((ref, combinedId) {
  final currentUserId = ref.watch(authStateChangesProvider).valueOrNull?.uid ?? '';
  if (currentUserId.isEmpty) return Stream.value([]);
  final isGroup = combinedId.startsWith('group_');
  final targetId = combinedId.replaceFirst(RegExp(r'^(group_|single_)'), '');
  return ref.watch(chatRepositoryProvider).getMediaMessages(currentUserId, targetId, isGroup);
});

final chatRoomStreamProvider = StreamProvider.autoDispose.family<Map<String, dynamic>?, String>((ref, combinedId) {
  final currentUserId = ref.watch(authStateChangesProvider).valueOrNull?.uid ?? '';
  if (currentUserId.isEmpty) return Stream.value(null);
  final isGroup = combinedId.startsWith('group_');
  final targetId = combinedId.replaceFirst(RegExp(r'^(group_|single_)'), '');
  return ref.watch(chatRepositoryProvider).getChatRoomStream(currentUserId, targetId, isGroup);
});

final userChatRoomsProvider = StreamProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  final currentUserId = ref.watch(authStateChangesProvider).valueOrNull?.uid ?? '';
  if (currentUserId.isEmpty) return Stream.value([]);
  return ref.watch(chatRepositoryProvider).getUserChatRooms(currentUserId);
});

class ChatRepository {
  final FirebaseFirestore _firestore;
  ChatRepository({required FirebaseFirestore firestore}) : _firestore = firestore;

  String getChatRoomId(String currentUserId, String targetId, bool isGroup) {
    if (isGroup) return targetId;
    final List<String> ids = [currentUserId, targetId]..sort();
    return ids.join('_');
  }

  // ==========================================
  // 1. TƯƠNG TÁC TIN NHẮN (GỬI, SỬA, XÓA, GHIM, REACT)
  // ==========================================
  Future<void> sendMessage({
    required String currentUserId,
    required String receiverId,
    required String text,
    MessageType type = MessageType.text,
    String? mediaUrl,
    String? replyToId,
    bool isGroup = false,
  }) async {
    final chatRoomId = getChatRoomId(currentUserId, receiverId, isGroup);
    final message = Message(
      id: '',
      senderId: currentUserId,
      receiverId: receiverId,
      text: text,
      type: type,
      mediaUrl: mediaUrl,
      replyToId: replyToId,
      readBy: [currentUserId],
      createdAt: DateTime.now(),
    );

    final msgRef = await _firestore
        .collection('chat_rooms')
        .doc(chatRoomId)
        .collection('messages')
        .add(message.toMap());

    String displayLastMessage = text;
    if (type == MessageType.image) {
      displayLastMessage = 'Đã gửi một ảnh 📸';
    } else if (type == MessageType.audio) {
      displayLastMessage = 'Đã gửi tin nhắn thoại 🎤';
    } else if (type == MessageType.video) {
      displayLastMessage = 'Đã gửi một video 🎬';
    } else if (type == MessageType.file) {
      displayLastMessage = 'Đã gửi một tệp tin 📁';
    }

    final Map<String, dynamic> roomUpdate = {
      'lastMessage': displayLastMessage,
      'lastMessageId': msgRef.id,
      'lastMessageSenderId': currentUserId,
      'lastMessageReadBy': [currentUserId],
      'lastTimestamp': FieldValue.serverTimestamp(),
    };

    if (!isGroup) {
      roomUpdate['users'] = [currentUserId, receiverId];
      roomUpdate['roomId'] = chatRoomId;
      roomUpdate['isGroup'] = false;
    }
    await _firestore.collection('chat_rooms').doc(chatRoomId).set(roomUpdate, SetOptions(merge: true));
  }

  Future<void> markAsRead(String currentUserId, String receiverId, String messageId, bool isGroup) async {
    if (currentUserId.isEmpty) return;
    final chatRoomId = getChatRoomId(currentUserId, receiverId, isGroup);
    await _firestore
        .collection('chat_rooms')
        .doc(chatRoomId)
        .collection('messages')
        .doc(messageId)
        .update({'readBy': FieldValue.arrayUnion([currentUserId])});
    await _firestore
        .collection('chat_rooms')
        .doc(chatRoomId)
        .update({'lastMessageReadBy': FieldValue.arrayUnion([currentUserId])});
  }

  // Thu hồi tin nhắn & cập nhật lastMessage nếu là tin mới nhất
  Future<void> recallMessage(String currentUserId, String receiverId, String messageId, bool isGroup) async {
    final chatRoomId = getChatRoomId(currentUserId, receiverId, isGroup);
    final roomRef = _firestore.collection('chat_rooms').doc(chatRoomId);

    await roomRef.collection('messages').doc(messageId).update({
      'isDeleted': true,
      'text': 'Tin nhắn đã bị thu hồi',
      'mediaUrl': null,
    });

    final roomSnap = await roomRef.get();
    final roomData = roomSnap.data();
    if (roomData == null) return;

    final bool isLatest = roomData['lastMessageId'] == messageId ||
        (roomData['lastMessageId'] == null &&
            (await roomRef.collection('messages').orderBy('createdAt', descending: true).limit(1).get())
                    .docs
                    .firstOrNull
                    ?.id ==
                messageId);

    if (isLatest) {
      await roomRef.update({'lastMessage': '🚫 Tin nhắn đã bị thu hồi'});
    }
  }

  // Chỉnh sửa tin nhắn & cập nhật lastMessage nếu là tin mới nhất
  Future<void> editMessage(
    String currentUserId,
    String receiverId,
    String messageId,
    String newText,
    bool isGroup,
  ) async {
    final chatRoomId = getChatRoomId(currentUserId, receiverId, isGroup);
    final roomRef = _firestore.collection('chat_rooms').doc(chatRoomId);

    await roomRef.collection('messages').doc(messageId).update({
      'text': newText,
      'isEdited': true,
    });

    final roomSnap = await roomRef.get();
    final roomData = roomSnap.data();
    if (roomData != null && roomData['lastMessageId'] == messageId) {
      await roomRef.update({'lastMessage': newText});
    }
  }

  // Thả Reaction (Tim, Haha, Like...)
  Future<void> reactToMessage(
    String currentUserId,
    String receiverId,
    String messageId,
    String emoji,
    bool isGroup,
  ) async {
    final chatRoomId = getChatRoomId(currentUserId, receiverId, isGroup);
    await _firestore
        .collection('chat_rooms')
        .doc(chatRoomId)
        .collection('messages')
        .doc(messageId)
        .update({'reactions.$currentUserId': emoji});
  }

  // Xóa Reaction
  Future<void> removeReaction(
    String currentUserId,
    String receiverId,
    String messageId,
    bool isGroup,
  ) async {
    final chatRoomId = getChatRoomId(currentUserId, receiverId, isGroup);
    await _firestore
        .collection('chat_rooms')
        .doc(chatRoomId)
        .collection('messages')
        .doc(messageId)
        .update({'reactions.$currentUserId': FieldValue.delete()});
  }

  // Ghim / Bỏ ghim tin nhắn
  Future<void> togglePinMessage(
    String currentUserId,
    String receiverId,
    String messageId,
    bool isGroup,
    bool isPinned,
  ) async {
    final chatRoomId = getChatRoomId(currentUserId, receiverId, isGroup);
    await _firestore
        .collection('chat_rooms')
        .doc(chatRoomId)
        .collection('messages')
        .doc(messageId)
        .update({'isPinned': isPinned});
  }

  Future<void> setTypingStatus(
    String currentUserId,
    String receiverId,
    bool isTyping,
    bool isGroup,
  ) async {
    if (currentUserId.isEmpty) return;
    final chatRoomId = getChatRoomId(currentUserId, receiverId, isGroup);
    final roomRef = _firestore.collection('chat_rooms').doc(chatRoomId);
    try {
      await roomRef.update({
        'typing': isTyping
            ? FieldValue.arrayUnion([currentUserId])
            : FieldValue.arrayRemove([currentUserId]),
      });
    } catch (_) {
      // Phòng chat 1-1 chưa được tạo (chưa có tin nhắn đầu tiên) -> bỏ qua để tránh tạo doc thiếu trường
    }
  }

  // Bật / Tắt thông báo (Mute) cho phòng chat
  Future<void> toggleMuteRoom(String roomId, String userId, bool isMuted) async {
    if (roomId.isEmpty || userId.isEmpty) return;
    await _firestore.collection('chat_rooms').doc(roomId).set({
      'mutedBy': isMuted ? FieldValue.arrayUnion([userId]) : FieldValue.arrayRemove([userId]),
    }, SetOptions(merge: true));
  }

  // ==========================================
  // 2. STREAMS (LẤY DỮ LIỆU REALTIME)
  // ==========================================
  Stream<List<Message>> getMessages(String currentUserId, String receiverId, bool isGroup) {
    final chatRoomId = getChatRoomId(currentUserId, receiverId, isGroup);
    return _firestore
        .collection('chat_rooms')
        .doc(chatRoomId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => Message.fromMap(doc.data(), doc.id)).toList());
  }

  Stream<List<Message>> getMediaMessages(String currentUserId, String receiverId, bool isGroup) {
    final chatRoomId = getChatRoomId(currentUserId, receiverId, isGroup);
    return _firestore
        .collection('chat_rooms')
        .doc(chatRoomId)
        .collection('messages')
        .where('type', whereIn: [MessageType.image.name, MessageType.audio.name])
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => Message.fromMap(doc.data(), doc.id)).toList());
  }

  Stream<Map<String, dynamic>?> getChatRoomStream(String currentUserId, String receiverId, bool isGroup) {
    final chatRoomId = getChatRoomId(currentUserId, receiverId, isGroup);
    return _firestore.collection('chat_rooms').doc(chatRoomId).snapshots().map((doc) => doc.data());
  }

  Stream<List<Map<String, dynamic>>> getUserChatRooms(String currentUserId) {
    if (currentUserId.isEmpty) return Stream.value([]);
    return _firestore
        .collection('chat_rooms')
        .where('users', arrayContains: currentUserId)
        .orderBy('lastTimestamp', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => doc.data()).toList());
  }

  // ==========================================
  // 3. QUẢN LÝ NHÓM
  // ==========================================
  Future<void> createGroupChat(
    String currentUserId,
    String groupName,
    List<String> memberIds, {
    String? groupAvatar,
  }) async {
    final members = List<String>.from(memberIds);
    if (!members.contains(currentUserId)) members.add(currentUserId);
    final groupRoomRef = _firestore.collection('chat_rooms').doc();
    await groupRoomRef.set({
      'roomId': groupRoomRef.id,
      'isGroup': true,
      'groupName': groupName,
      'groupAvatar': groupAvatar ?? '',
      'adminId': currentUserId,
      'users': members,
      'typing': <String>[],
      'mutedBy': <String>[],
      'lastMessage': 'Nhóm đã được tạo 🎉',
      'lastMessageSenderId': currentUserId,
      'lastMessageReadBy': [currentUserId],
      'lastTimestamp': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateGroupName(String roomId, String newName) async {
    await _firestore.collection('chat_rooms').doc(roomId).update({'groupName': newName});
  }

  Future<void> updateGroupAvatar(String roomId, String newAvatarUrl) async {
    await _firestore.collection('chat_rooms').doc(roomId).update({'groupAvatar': newAvatarUrl});
  }

  // Rời khỏi nhóm & tự động chuyển quyền Admin nếu người rời là Admin
  Future<void> leaveGroup(String roomId, String currentUserId) async {
    final roomRef = _firestore.collection('chat_rooms').doc(roomId);
    await _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(roomRef);
      if (!snap.exists) return;

      final data = snap.data() ?? {};
      final users = List<String>.from(data['users'] ?? []);
      users.remove(currentUserId);

      final Map<String, dynamic> updates = {
        'users': FieldValue.arrayRemove([currentUserId]),
        'mutedBy': FieldValue.arrayRemove([currentUserId]),
      };

      if (data['adminId'] == currentUserId && users.isNotEmpty) {
        updates['adminId'] = users.first;
      }

      transaction.update(roomRef, updates);
    });
  }

  Future<void> addMembersToGroup(String roomId, List<String> newMemberIds) async {
    await _firestore.collection('chat_rooms').doc(roomId).update({
      'users': FieldValue.arrayUnion(newMemberIds),
    });
  }

  Future<void> kickMember(String roomId, String memberId) async {
    await _firestore.collection('chat_rooms').doc(roomId).update({
      'users': FieldValue.arrayRemove([memberId]),
      'mutedBy': FieldValue.arrayRemove([memberId]),
    });
  }
}
