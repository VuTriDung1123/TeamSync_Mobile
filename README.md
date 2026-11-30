<div align="center">

# 🌸 TeamSync Mobile

**Không gian làm việc số đa nền tảng — Kết hợp Trò chuyện Thời gian thực (OTT Chat) & Quản lý Công việc (Agile/Kanban)**

[![Flutter](https://img.shields.io/badge/Flutter-3.10+-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.10+-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Riverpod](https://img.shields.io/badge/State-Riverpod-00B4AB)](https://riverpod.dev)
[![Firebase](https://img.shields.io/badge/Backend-Firebase-FFCA28?logo=firebase&logoColor=black)](https://firebase.google.com)
[![Cloudinary](https://img.shields.io/badge/Media-Cloudinary-3448C5?logo=cloudinary&logoColor=white)](https://cloudinary.com)
[![License: MIT](https://img.shields.io/badge/License-MIT-pink.svg)](#giấy-phép)

</div>

---

## 📖 Tổng quan dự án

**TeamSync** là ứng dụng di động đa nền tảng được xây dựng bằng **Flutter** theo phong cách thiết kế **Sakura** hiện đại (tone nền `#FFF5F7` kết hợp font **Nunito** và hỗ trợ đầy đủ **Dark Mode**). Ứng dụng giải quyết trọn vẹn hai nhu cầu cốt lõi của làm việc nhóm trong cùng một không gian duy nhất:

- **Giao tiếp thời gian thực (Realtime Chat):** Nhắn tin cá nhân 1-1, trò chuyện nhóm, tin nhắn thoại, gọi thoại/video và các tương tác chuẩn OTT.
- **Quản lý công việc (Task Management):** Không gian dự án phân quyền RBAC, bảng Kanban kéo thả 4 cột, lịch biểu Deadline, biểu đồ thống kê và xuất báo cáo PDF.

> ⚠️ **Lưu ý:** Đây là dự án cá nhân phục vụ học tập và xây dựng Portfolio. Các file chứa khóa bảo mật (`.env`, `google-services.json`, `GoogleService-Info.plist`, `firebase_options.dart`) không được đẩy lên repository — xem mục [Hướng dẫn cài đặt](#-hướng-dẫn-cài-đặt--chạy-dự-án) bên dưới để cấu hình trước khi chạy.

---

## ✨ Tính năng chính

### 🔐 1. Xác thực & Hồ sơ người dùng
- Đăng ký / Đăng nhập bằng **Email & Password**, **Google** và **GitHub** qua Firebase Auth, kèm khôi phục mật khẩu.
- Tự động duy trì phiên đăng nhập & điều hướng thông minh bằng **GoRouter** (`refreshListenable`).
- Cập nhật tên hiển thị, trạng thái cá nhân và ảnh đại diện (nén ảnh & tải trực tiếp qua **Cloudinary API**).
- Theo dõi trạng thái hoạt động thời gian thực (**Presence:** Online / Hoạt động X phút trước) và chuyển đổi **Light / Dark Mode**.

### 💬 2. Hệ thống Trò chuyện Thời gian thực (OTT Chat)
- **Chat 1-1 & Group Chat:** Tự động sinh mã phòng 1-1 từ cặp UID hoặc UUID cho nhóm; hiển thị tên & avatar từng thành viên trong nhóm.
- **Tương tác nâng cao:**
  - **Vuốt sang phải để Trả lời (Reply):** Nhấn vào khối trích dẫn để tự động cuộn và nháy sáng tin nhắn gốc.
  - **Thả cảm xúc (Reactions):** Nhấn giữ chọn Emoji (`👍`, `❤️`, `😂`, `😮`, `😢`, `😡`) và gom nhóm số lượng dưới bong bóng chat.
  - **Chuyển tiếp (Forward), Chỉnh sửa (Edit), Thu hồi (Recall)** và **Ghim tin nhắn (Pin)** lên thanh nổi đầu khung chat.
  - **Realtime Typing Indicator** (`Đang gõ...`) và **Read Receipts** (`Đã gửi` / `Đã xem` kèm danh sách người đã đọc trong nhóm).
- **Đa phương tiện & Cuộc gọi:** Gửi hình ảnh (xem full-screen zoomable + **Media Gallery**), ghi âm & phát **tin nhắn thoại (Voice Message)**, tìm kiếm trong đoạn chat, và gọi thoại/video qua **ZegoCloud**.
- **Quản trị Nhóm:** Đổi tên/ảnh nhóm realtime, thêm/kick thành viên (chỉ Admin), rời nhóm (tự động chuyển quyền Admin cho thành viên tiếp theo) và **Mute** thông báo lưu đồng bộ trên Firestore.

### 📋 3. Quản lý Công việc & Dự án (Agile / Kanban)
- **Không gian Dự án & RBAC:** Tạo/chỉnh sửa dự án với mã màu định danh; phân quyền 3 cấp **Owner / Admin / Member** (Owner có quyền phân quyền Admin, xóa thành viên và xóa toàn bộ dự án kèm task con).
- **Bảng Kanban Kéo Thả:** 4 cột chuẩn (`CẦN LÀM`, `ĐANG LÀM`, `ĐANG DUYỆT`, `HOÀN THÀNH`) sử dụng `LongPressDraggable` & `DragTarget`, đồng bộ trạng thái tức thì và hỗ trợ lọc theo độ ưu tiên (`High / Medium / Low`).
- **Calendar View:** Chọn ngày trên lịch tháng để xem nhanh các công việc tới hạn.
- **Chi tiết Task thông minh:** Dùng chung 1 Action Sheet cho Tạo mới & Chỉnh sửa, hỗ trợ gán nhiều người phụ trách (bao gồm cả chính mình), Tags/Labels, Deadline và **Checklist công việc con đồng bộ realtime kèm thanh tiến trình (`LinearProgressIndicator`)**.
- **Dashboard & Báo cáo PDF:** Biểu đồ tròn (`fl_chart`) thống kê trạng thái công việc và **xuất báo cáo PDF** hỗ trợ phân trang tự động & tiếng Việt Unicode.

### 🔎 4. Tìm kiếm Toàn cục & Thông báo Đẩy
- **Global Search:** Tìm kiếm xuyên suốt cả **Công việc** lẫn **Tin nhắn** và bấm để mở thẳng chi tiết công việc hoặc phòng chat tương ứng.
- **Thông báo (Notifications):** Kết hợp Local Notifications và **Firebase Cloud Messaging (FCM)** với **Cloud Functions v2** (`functions/index.js`) gửi đẩy khi có công việc mới hoặc tin nhắn mới (tôn trọng trạng thái Mute).

---

## 📸 Ảnh chụp màn hình

<div align="center">
  <table>
    <tr>
      <td align="center">
        <img src="assets/images/screenshot_1_placeholder.jpg" width="190" alt="Màn hình Trang chủ" />
        <br /><sub><b>Trang chủ (Home)</b></sub>
      </td>
      <td align="center">
        <img src="assets/images/screenshot_2_placeholder.jpg" width="190" alt="Màn hình Trò chuyện" />
        <br /><sub><b>Trò chuyện (Realtime Chat)</b></sub>
      </td>
      <td align="center">
        <img src="assets/images/screenshot_3_placeholder.jpg" width="190" alt="Bảng Kanban" />
        <br /><sub><b>Bảng Kanban (Tasks)</b></sub>
      </td>
      <td align="center">
        <img src="assets/images/screenshot_4_placeholder.jpg" width="190" alt="Cài đặt hồ sơ" />
        <br /><sub><b>Hồ sơ & Cài đặt</b></sub>
      </td>
    </tr>
  </table>
</div>

---

## 🛠️ Công nghệ sử dụng

| Lớp hệ thống | Công nghệ / Thư viện |
| :--- | :--- |
| **Client Framework** | Flutter 3.10+, Dart 3.10+ |
| **State Management & Routing** | `flutter_riverpod`, `go_router` |
| **Backend (BaaS)** | Firebase Auth, Cloud Firestore, Firebase Cloud Messaging, Cloud Functions v2 (Node.js 24) |
| **Media & Storage** | Cloudinary REST API (`dio`, `image_picker`), `flutter_secure_storage`, `shared_preferences` |
| **Voice & Video Call** | `record`, `audioplayers`, `zego_uikit_prebuilt_call` |
| **UI/UX, Biểu đồ & Báo cáo** | `google_fonts` (Nunito), `gap`, `fl_chart`, `pdf`, `open_filex` |

---

## 📁 Cấu trúc thư mục

```text
teamsync_mobile/
├── functions/                     # Firebase Cloud Functions v2 (Push FCM cho Chat & Task)
│   ├── index.js
│   └── package.json
├── lib/
│   ├── core/
│   │   ├── routes/                # Cấu hình GoRouter & Auth redirect
│   │   └── utils/                 # Presence, Push Notification, PDF Report, Theme, SecureStorage
│   ├── features/
│   │   ├── auth/                  # Đăng nhập, Đăng ký, Quên mật khẩu, HomeScreen, User Repository
│   │   ├── chat/                  # Chat 1-1 & Group, Media/Search/Settings, AudioBubble, CallScreen
│   │   ├── profile/               # Hồ sơ cá nhân, đổi Avatar/Mật khẩu, Dark Mode
│   │   ├── projects/              # Project & Task Models/Repositories, Kanban/Calendar/Dashboard, RBAC
│   │   └── search/                # Global Search (Công việc & Tin nhắn)
│   └── main.dart                  # Điểm khởi chạy, Theme Sakura/Dark & ProviderScope
├── firestore.indexes.json         # Định nghĩa Composite Indexes cho Cloud Firestore
├── firebase.json                  # Cấu hình Firebase CLI (Flutter, Firestore, Functions)
└── pubspec.yaml
```

---

## 🗄️ Cấu trúc Firestore Schema

- **`users/{uid}`:** `{ uid, name, email, avatar, statusMessage, fcmToken, isOnline, lastSeen, createdAt }`
- **`chat_rooms/{roomId}`:** `{ roomId, isGroup, groupName, groupAvatar, adminId, users, mutedBy, typing, lastMessage, lastMessageId, lastMessageSenderId, lastMessageReadBy, lastTimestamp }`
  - **Sub-collection `messages/{messageId}`:** `{ senderId, receiverId, text, type, mediaUrl, replyToId, isDeleted, isEdited, isPinned, reactions, readBy, createdAt }`
- **`projects/{projectId}`:** `{ name, description, colorHex, memberIds, roles, createdBy, createdAt }`
- **`tasks/{taskId}`:** `{ projectId, title, description, status, priority, assigneeIds, tags, checklist, deadline, createdBy, createdAt, updatedAt }`

---

## 🚀 Hướng dẫn cài đặt & chạy dự án

### Yêu cầu hệ thống
- [Flutter SDK](https://docs.flutter.dev/get-started/install) `>= 3.10.4`
- Android Studio / Xcode / VS Code
- Tài khoản [Firebase](https://console.firebase.google.com/) và [Cloudinary](https://cloudinary.com/) (tùy chọn [ZegoCloud](https://www.zegocloud.com/) nếu dùng gọi thoại/video)

### Các bước thực hiện

**1. Clone dự án & cài đặt dependencies**
```bash
git clone https://github.com/VuTriDung1123/TeamSync_Mobile.git
cd TeamSync_Mobile
flutter pub get
```

**2. Cấu hình Firebase**
- Tạo project trên Firebase Console, bật **Authentication** (Email/Password, Google, GitHub) và **Cloud Firestore**.
- Chạy `flutterfire configure` (hoặc đặt thủ công `android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist` và `lib/firebase_options.dart`).
- Triển khai Composite Indexes cho Firestore:
```bash
firebase deploy --only firestore:indexes
```

**3. Tạo file biến môi trường `.env` tại thư mục gốc**
```env
# Bắt buộc cho upload ảnh đại diện, ảnh chat & tin nhắn thoại
CLOUDINARY_CLOUD_NAME=your_cloud_name
CLOUDINARY_UPLOAD_PRESET=your_unsigned_upload_preset

# Tùy chọn — chỉ cần nếu sử dụng tính năng gọi thoại / video ZegoCloud
ZEGO_APP_ID=your_zego_app_id
ZEGO_APP_SIGN=your_zego_app_sign
```

**4. (Tùy chọn) Triển khai Cloud Functions cho Push Notifications**
```bash
cd functions
npm install
cd ..
firebase deploy --only functions
```

**5. Chạy ứng dụng**
```bash
flutter run
```

---

## 📄 Giấy phép

Dự án được phát hành theo giấy phép **MIT License**. Bạn có thể tự do tham khảo, học tập và phát triển mở rộng.
