const functions = require('firebase-functions');
const admin = require('firebase-admin');
admin.initializeApp();

// Lắng nghe sự kiện: Task mới được tạo
exports.sendTaskNotification = functions.firestore
  .document('tasks/{taskId}')
  .onCreate(async (snap, context) => {
    const task = snap.data();
    
    // Nếu task này không được giao cho ai (assigneeIds trống)
    if (!task.assigneeIds || task.assigneeIds.length === 0) return null;

    // Lấy thông tin người được giao
    const promises = task.assigneeIds.map(uid => admin.firestore().collection('users').doc(uid).get());
    const userDocs = await Promise.all(promises);

    const tokens = [];
    userDocs.forEach(doc => {
      const user = doc.data();
      if (user && user.fcmToken) {
        tokens.push(user.fcmToken);
      }
    });

    if (tokens.length === 0) {
      console.log('Không có FCM Token nào hợp lệ');
      return null;
    }

    const payload = {
      notification: {
        title: 'Có công việc mới! 📋',
        body: `Bạn vừa được giao phụ trách task: "${task.title}"`,
      },
    };

    try {
      await admin.messaging().sendToDevice(tokens, payload);
      console.log('✅ Đã bắn thông báo Task thành công');
    } catch (error) {
      console.error('❌ Lỗi khi bắn thông báo:', error);
    }
    return null;
  });

// Lắng nghe sự kiện: Tin nhắn mới được tạo
exports.sendMessageNotification = functions.firestore
  .document('chat_rooms/{roomId}/messages/{messageId}')
  .onCreate(async (snap, context) => {
    const message = snap.data();
    const roomId = context.params.roomId;

    // Lấy thông tin phòng chat để biết ai trong phòng
    const roomDoc = await admin.firestore().collection('chat_rooms').doc(roomId).get();
    if (!roomDoc.exists) return null;

    const room = roomDoc.data();
    const usersInRoom = room.users || [];
    
    // Bỏ qua người gửi
    const receiverIds = usersInRoom.filter(uid => uid !== message.senderId);
    if (receiverIds.length === 0) return null;

    // Lấy tên người gửi
    let senderName = 'Ai đó';
    const senderDoc = await admin.firestore().collection('users').doc(message.senderId).get();
    if (senderDoc.exists) {
      senderName = senderDoc.data().name || senderName;
    }

    // Lấy token của người nhận
    const promises = receiverIds.map(uid => admin.firestore().collection('users').doc(uid).get());
    const userDocs = await Promise.all(promises);

    const tokens = [];
    userDocs.forEach(doc => {
      const user = doc.data();
      if (user && user.fcmToken) {
        tokens.push(user.fcmToken);
      }
    });

    if (tokens.length === 0) return null;

    let bodyText = message.text;
    if (message.type === 'image') bodyText = '📸 Đã gửi một hình ảnh';
    else if (message.type === 'voice') bodyText = '🎤 Đã gửi một tin nhắn thoại';

    let titleText = room.isGroup ? `${room.groupName || 'Nhóm'}` : senderName;
    let finalBody = room.isGroup ? `${senderName}: ${bodyText}` : bodyText;

    const payload = {
      notification: {
        title: titleText,
        body: finalBody,
      },
    };

    try {
      await admin.messaging().sendToDevice(tokens, payload);
      console.log('✅ Đã bắn thông báo Tin nhắn thành công');
    } catch (error) {
      console.error('❌ Lỗi khi bắn thông báo tin nhắn:', error);
    }
    return null;
  });