const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const admin = require('firebase-admin');

admin.initializeApp();

// Lắng nghe sự kiện: Task mới được tạo
exports.sendTaskNotification = onDocumentCreated('tasks/{taskId}', async (event) => {
  const snap = event.data;
  if (!snap) return null;

  const task = snap.data();
  if (!task || !Array.isArray(task.assigneeIds) || task.assigneeIds.length === 0) {
    return null;
  }

  // Bỏ qua người tạo nếu tự giao cho chính mình (chỉ thông báo người khác)
  const targetIds = task.assigneeIds.filter((uid) => uid && uid !== task.createdBy);
  if (targetIds.length === 0) return null;

  const userDocs = await Promise.all(
    targetIds.map((uid) => admin.firestore().collection('users').doc(uid).get()),
  );

  const tokens = [];
  userDocs.forEach((doc) => {
    const user = doc.data();
    if (user && typeof user.fcmToken === 'string' && user.fcmToken.length > 0) {
      tokens.push(user.fcmToken);
    }
  });

  if (tokens.length === 0) {
    console.log('Không có FCM Token nào hợp lệ cho task mới');
    return null;
  }

  try {
    const response = await admin.messaging().sendEachForMulticast({
      tokens,
      notification: {
        title: 'Có công việc mới! 📋',
        body: `Bạn vừa được giao phụ trách task: "${task.title || 'Công việc mới'}"`,
      },
      data: {
        type: 'task',
        taskId: event.params.taskId,
        projectId: String(task.projectId || ''),
      },
    });
    console.log(`✅ Đã gửi thông báo Task: ${response.successCount}/${tokens.length} thành công`);
  } catch (error) {
    console.error('❌ Lỗi khi bắn thông báo Task:', error);
  }
  return null;
});

// Lắng nghe sự kiện: Tin nhắn mới được tạo
exports.sendMessageNotification = onDocumentCreated(
  'chat_rooms/{roomId}/messages/{messageId}',
  async (event) => {
    const snap = event.data;
    if (!snap) return null;

    const message = snap.data();
    if (!message) return null;

    const roomId = event.params.roomId;
    const roomDoc = await admin.firestore().collection('chat_rooms').doc(roomId).get();
    if (!roomDoc.exists) return null;

    const room = roomDoc.data() || {};
    const usersInRoom = Array.isArray(room.users) ? room.users : [];
    const mutedBy = Array.isArray(room.mutedBy) ? room.mutedBy : [];

    // Bỏ qua người gửi và các thành viên đã tắt thông báo (Mute)
    const receiverIds = usersInRoom.filter(
      (uid) => uid && uid !== message.senderId && !mutedBy.includes(uid),
    );
    if (receiverIds.length === 0) return null;

    // Lấy tên người gửi
    let senderName = 'Ai đó';
    if (message.senderId) {
      const senderDoc = await admin.firestore().collection('users').doc(message.senderId).get();
      if (senderDoc.exists && senderDoc.data().name) {
        senderName = senderDoc.data().name;
      }
    }

    // Lấy FCM token của người nhận
    const userDocs = await Promise.all(
      receiverIds.map((uid) => admin.firestore().collection('users').doc(uid).get()),
    );

    const tokens = [];
    userDocs.forEach((doc) => {
      const user = doc.data();
      if (user && typeof user.fcmToken === 'string' && user.fcmToken.length > 0) {
        tokens.push(user.fcmToken);
      }
    });

    if (tokens.length === 0) return null;

    let bodyText = message.text || '';
    if (message.type === 'image') {
      bodyText = '📸 Đã gửi một hình ảnh';
    } else if (message.type === 'audio' || message.type === 'voice') {
      bodyText = '🎤 Đã gửi một tin nhắn thoại';
    } else if (message.type === 'file') {
      bodyText = '📁 Đã gửi một tệp tin';
    }

    const titleText = room.isGroup ? `${room.groupName || 'Nhóm'}` : senderName;
    const finalBody = room.isGroup ? `${senderName}: ${bodyText}` : bodyText;

    try {
      const response = await admin.messaging().sendEachForMulticast({
        tokens,
        notification: {
          title: titleText,
          body: finalBody,
        },
        data: {
          type: 'chat',
          roomId: String(roomId),
          isGroup: String(Boolean(room.isGroup)),
        },
      });
      console.log(`✅ Đã gửi thông báo Tin nhắn: ${response.successCount}/${tokens.length} thành công`);
    } catch (error) {
      console.error('❌ Lỗi khi bắn thông báo Tin nhắn:', error);
    }
    return null;
  },
);
