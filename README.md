# 🌸 TeamSync - Digital Workspace

<div align="center">
  <!-- Thêm ảnh logo hoặc banner chính của dự án vào đây -->
  <img src="assets/images/banner_placeholder.png" alt="TeamSync Banner" width="100%" />
</div>

<br/>

**TeamSync** là một ứng dụng di động đa nền tảng (Cross-platform Mobile App) cung cấp giải pháp không gian làm việc số (Digital Workspace). Ứng dụng tích hợp sâu hai mảng cốt lõi: **Giao tiếp thời gian thực (Realtime Chat)** và **Quản lý luồng công việc (Task Management)**.

> ⚠️ **Lưu ý quan trọng**: Đây là một **Dự án Cá nhân** được xây dựng với mục đích học tập và phát triển kỹ năng (Personal/Portfolio Project). Nếu bạn muốn clone hoặc tải mã nguồn về chạy thử, vui lòng tự cấu hình Firebase và các API Key bên thứ 3 (như ZegoCloud) của riêng bạn.

---

## ✨ Tính năng nổi bật

### 💬 1. Giao tiếp Thời gian thực (Realtime Chat)

- **Chat 1-1 & Group Chat**: Trò chuyện trực tiếp hoặc tạo nhóm dự án với số lượng thành viên không giới hạn.
- **Trạng thái Hoạt động (Presence)**: Hiển thị chấm xanh 🟢 khi người dùng online và "Hoạt động x phút trước" khi họ tắt app.
- **Trạng thái Tin nhắn**: Đã gửi, đã nhận, và Đã xem (Read receipts).
- **Gọi thoại & Video Call**: Tích hợp SDK ZegoCloud hỗ trợ gọi điện trực tiếp hoặc họp nhóm trực tuyến.

### 📋 2. Quản lý Công việc (Task Management)

- **Kanban Board**: Quản lý trạng thái công việc (Cần làm, Đang làm, Review, Hoàn thành) trực quan qua bảng kéo thả.
- **Calendar View**: Theo dõi Deadline công việc theo lịch biểu.
- **Dashboard & Báo cáo**: Biểu đồ thống kê tự động về tiến độ dự án. Hỗ trợ **Xuất báo cáo PDF** trực tiếp từ app.

### 🎨 3. UI/UX Hiện đại & Tính năng bổ trợ

- **Giao diện Sakura & Dark Mode**: Thiết kế hiện đại với tone màu Sakura nhẹ nhàng, tích hợp sẵn Dark Mode để bảo vệ mắt khi làm việc ban đêm.
- **Global Search (Tìm kiếm toàn cục)**: Tìm nhanh nội dung tin nhắn cũ hoặc công việc chỉ với một từ khóa.

---

## 📸 Ảnh chụp màn hình (Screenshots)

<!-- Bạn hãy chụp ảnh màn hình các chức năng và sửa đường dẫn src ở dưới nhé -->
<div align="center">
  <table style="width:100%">
    <tr>
      <td align="center">
        <img src="assets/images/screenshot_1_placeholder.jpg" width="200" alt="Màn hình Trang chủ"/>
        <br/><b>Trang chủ (Home)</b>
      </td>
      <td align="center">
        <img src="assets/images/screenshot_2_placeholder.jpg" width="200" alt="Màn hình Trò chuyện"/>
        <br/><b>Trò chuyện (Chat)</b>
      </td>
      <td align="center">
        <img src="assets/images/screenshot_3_placeholder.jpg" width="200" alt="Màn hình Kanban"/>
        <br/><b>Bảng Kanban (Tasks)</b>
      </td>
      <td align="center">
        <img src="assets/images/screenshot_4_placeholder.jpg" width="200" alt="Màn hình Cài đặt"/>
        <br/><b>Màn hình Cài đặt</b>
      </td>
    </tr>
  </table>
</div>

---

## 🛠️ Công nghệ sử dụng (Tech Stack)

- **Framework**: [Flutter](https://flutter.dev/) (Dart)
- **Backend (BaaS)**: [Firebase](https://firebase.google.com/)
  - Authentication (Email & Google)
  - Cloud Firestore (Database)
  - Firebase Cloud Messaging (Push Notifications)
- **State Management**: [Riverpod](https://riverpod.dev/)
- **Third-party Services**:
  - [ZegoCloud](https://www.zegocloud.com/) (Call UIKit)
  - [pdf](https://pub.dev/packages/pdf) (PDF Generation)
  - [fl_chart](https://pub.dev/packages/fl_chart) (Charts)

---

## 🚀 Hướng dẫn cài đặt và chạy dự án

### Yêu cầu hệ thống

- Cài đặt [Flutter SDK](https://docs.flutter.dev/get-started/install) (Phiên bản >= 3.10.x).
- Android Studio / VS Code.
- Môi trường phát triển cho Android hoặc iOS.

### Các bước cài đặt

**1. Clone dự án**

```bash
git clone https://github.com/VuTriDung1123/TeamSync_Mobile.git
cd TeamSync_Mobile
```

**2. Cài đặt các packages**

```bash
flutter clean
flutter pub get
```

**3. Cấu hình Firebase (Bắt buộc)**
Vì lý do bảo mật, file `google-services.json` (Android) và `GoogleService-Info.plist` (iOS) không được đưa lên GitHub. Bạn cần phải:

- Tạo một Project trên [Firebase Console](https://console.firebase.google.com/).
- Bật tính năng **Authentication** (Email/Password & Google) và **Firestore Database**.
- Tải file cấu hình Firebase và đặt vào đúng vị trí:
  - `android/app/google-services.json`
  - `ios/Runner/GoogleService-Info.plist`

**4. Cấu hình Biến môi trường (.env)**
Tạo một file có tên `.env` ở thư mục gốc của dự án và thêm thông tin ZegoCloud của bạn (nếu bạn muốn dùng tính năng gọi điện):

```env
ZEGO_APP_ID=your_zego_app_id
ZEGO_APP_SIGN=your_zego_app_sign
```

**5. Chạy ứng dụng**

```bash
flutter run
```

---

## 🤝 Đóng góp (Contributing)

Vì đây là dự án cá nhân (Personal Project) phục vụ cho mục đích học tập và xây dựng Portfolio, các Pull Requests tính năng mới có thể không được merge thường xuyên. Tuy nhiên, nếu bạn phát hiện bug hoặc muốn tối ưu code, tôi rất trân trọng mọi đóng góp!

## 📝 Giấy phép (License)

Dự án được phân phối dưới giấy phép **MIT License**. Bạn có thể sử dụng và tham khảo mã nguồn một cách tự do. Chi tiết xem tại file [LICENSE](LICENSE).
