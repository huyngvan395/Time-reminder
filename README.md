<div align="center">
  <img src="assets/icon/app_icon.png" width="110" alt="ChronoGlass Icon" />

  # ChronoGlass — Ứng dụng Nhắc nhở Thời gian & Báo thức Thông minh

  **Đặt lịch nhắc nhở theo ngày dương lịch chính xác, chọn hàng loạt nhiều ngày cùng lúc, lặp lại linh hoạt & báo thức toàn màn hình, với giao diện gọn gàng, dễ đọc.**

  <p>
    <img src="https://github.com/huyngvan395/Time-reminder/actions/workflows/android-release.yml/badge.svg" alt="Build Status" />
    <!-- VERSION_BADGE_START --><img src="https://img.shields.io/badge/Phiên_bản-v1.0.13-38BDF8?style=flat-square" alt="Latest Version" /><!-- VERSION_BADGE_END -->
    <img src="https://img.shields.io/badge/Nền_tảng-Android_6.0+-818CF8?style=flat-square" alt="Platform" />
    <img src="https://img.shields.io/badge/Flutter-3.x_Dart_3-02569B?style=flat-square&logo=flutter" alt="Flutter" />
  </p>
</div>

---

## 📥 Tải xuống ứng dụng (Android APK)

Cài đặt trực tiếp bản phát hành chính thức mới nhất của **ChronoGlass** (được biên dịch tự động qua GitHub Actions):

<!-- RELEASE_INFO_START -->
- **Phiên bản mới nhất:** `v1.0.13`
- **Cập nhật lần cuối:** `27/12/2026`
- **Tải trực tiếp file cài đặt:** 👉 **[Tải ChronoGlass-v1.0.13.apk](https://github.com/huyngvan395/Time-reminder/releases/download/v1.0.13/ChronoGlass-v1.0.13.apk)**
- **Trang tổng hợp các bản phát hành:** [GitHub Releases](https://github.com/huyngvan395/Time-reminder/releases)
<!-- RELEASE_INFO_END -->

> **Lưu ý khi cài đặt APK trên Android:** Sau khi tải file `.apk`, mở file và cho phép *"Cài đặt ứng dụng từ nguồn này"*. Lần đầu mở ứng dụng, hãy mở **Cài đặt → Độ tin cậy của báo thức** và bật các quyền còn thiếu, nhất là Báo thức chính xác và Không giới hạn pin (đặc biệt trên MIUI, ColorOS, OneUI).

---

## ✨ Tính năng nổi bật

### 🗓️ Đặt lịch chính xác theo ngày (Điểm khác biệt cốt lõi)
- **Chọn ngày chính xác (`DD/MM/YYYY`) & Giờ (`HH:MM`):** Không bị giới hạn theo các thứ cố định trong tuần như ứng dụng đồng hồ mặc định.
- **Chọn nhiều ngày cùng lúc (Multi-Date Batch):** Chạm chọn nhiều ngày bất kỳ trên lịch (VD: `12/10`, `19/10`, `03/11`) để tạo hàng loạt nhắc nhở liên kết trong một lần lưu.
- **Lặp lại linh hoạt:** Một lần (tự động lưu trữ sau khi hoàn thành), theo các thứ trong tuần, hàng tháng theo ngày cố định hoặc **ngày cuối cùng của tháng**, hàng năm / sinh nhật (tự động tính tuổi/năm kỷ niệm), và chu kỳ tùy chỉnh mỗi *N* ngày/giờ.
- **Nhắc trước (Pre-Reminders):** Cấu hình thông báo sớm trước 5 phút, 15 phút, 1 giờ, 1 ngày hoặc tùy chỉnh số phút.

### 🔔 Báo thức mạnh mẽ & Thử thách tắt báo thức
- **Báo thức hiện đúng lúc, đúng chỗ:** Toàn màn hình khi máy đang khóa, thanh nổi có nút `Báo lại` / `Tắt` khi bạn đang dùng ứng dụng khác. Chuông lặp với âm lượng tăng dần và rung liên tục.
- **Không reo vô tận:** Sau 10 phút không ai tắt, báo thức tự im, ghi là *Bỏ lỡ* và gửi thông báo.
- **Thử thách tắt báo thức (Dismiss Challenges):** Trượt để tắt (*Slide to Dismiss*), Giữ 3 giây (*Hold 3s*), hoặc Giải phép tính nhanh (*Quick Math*) chống tắt nhầm khi buồn ngủ.
- **Báo lại thông minh (Smart Snooze):** Tùy chỉnh chu kỳ báo lại (5p / 10p / 15p / 30p) và giới hạn số lần báo lại tối đa. Báo lại không làm lệch giờ của lịch lặp.

### 🎵 Trình quản lý Nhạc chuông tích hợp & Nhập từ máy
- **18 nhạc chuông có sẵn:** 6 giai điệu ChronoGlass, 9 chuông phổ biến trên máy Android (*Oxygen*, *Argon*, *Helium*…) và 3 kiểu đồng hồ báo thức (đồng hồ điện tử, còi, gà gáy). Chuông Android và đồng hồ lấy từ [Android Open Source Project](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/data/sounds), giấy phép [Apache 2.0](assets/sounds/LICENSE-AOSP.txt).
- **Nhập nhạc chuông từ thiết bị:** Hỗ trợ `.mp3`, `.m4a`, `.wav`, `.ogg`, `.aac`, tự động sao chép vào bộ nhớ riêng của ứng dụng để luôn phát ổn định kể cả sau khi khởi động lại máy.
- **Nghe thử trực tiếp** ngay trong giao diện chọn nhạc chuông ở cả phần Cài đặt chung lẫn từng lịch nhắc riêng biệt.

### 🎨 Giao diện hiện đại & Tiện ích toàn diện
- **Sáng, Tối hoặc theo hệ thống:** Danh sách nhóm theo Quá giờ, Hôm nay, Ngày mai…; có tìm kiếm và bộ lọc.
- **Thao tác nhanh:** Vuốt phải để hoàn thành, vuốt trái để xóa, luôn có nút *Hoàn tác*.
- **Hỗ trợ đầy đủ:** Công việc con (Checklist), Danh mục & Thẻ màu tùy chỉnh, Mẫu tạo nhanh, Nhật ký hoạt động (Hoàn thành / Báo lại / Bỏ lỡ), Sao lưu & Khôi phục `.json`, Song ngữ **Tiếng Việt / English**.
- **Độ tin cậy hệ thống:** Tự động đặt lại toàn bộ báo thức sau khi khởi động lại máy, đổi giờ hoặc cập nhật ứng dụng, kèm thẻ kiểm tra quyền và hướng dẫn tắt giới hạn pin cho các hãng OEM.

---

## 🛠️ Công nghệ & Kiến trúc

| Thành phần | Công nghệ sử dụng |
| :--- | :--- |
| **Framework** | Flutter 3.x (Dart 3+) — Clean Architecture (`domain`, `data`, `services`, `presentation`) |
| **Quản lý trạng thái** | `flutter_bloc` + `equatable` |
| **Lưu trữ Offline-First** | `sqflite` (đánh chỉ mục lịch nhắc & nhật ký) + `hive_flutter` (cài đặt & nhạc chuông) |
| **Động cơ Báo thức** | Kotlin gốc trên Android (`AlarmManager.setAlarmClock` + foreground service); `flutter_local_notifications` trên iOS |
| **Âm thanh & Rung** | `audioplayers` + `vibration` + `wakelock_plus` |
| **Hệ thống & Sao lưu** | `permission_handler`, `device_info_plus`, `file_picker`, `share_plus` |

---

## 💻 Hướng dẫn build cục bộ (Dành cho lập trình viên)

```bash
# 1. Clone kho mã nguồn
git clone https://github.com/huyngvan395/Time-reminder.git
cd Time-reminder

# 2. Cài đặt thư viện
flutter pub get

# 3. Kiểm tra phân tích mã nguồn & chạy unit tests
flutter analyze
flutter test
(cd android && ./gradlew :app:testDebugUnitTest -x compileFlutterBuildDebug)

# 4. Chạy trên thiết bị / máy ảo Android
flutter run

# 5. Biên dịch bản phát hành APK (Release)
flutter build apk --release
```

File APK sau khi build nằm tại: `build/app/outputs/flutter-apk/app-release.apk`.

---

## 🤖 Tự động hóa CI/CD (GitHub Actions)

Mỗi khi mã nguồn mới được push lên nhánh `main`, workflow [`.github/workflows/android-release.yml`](.github/workflows/android-release.yml) sẽ tự động:
1. Kiểm tra khóa ký trong GitHub Secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`), rồi chạy `flutter analyze` và `flutter test`.
2. Biên dịch bản `flutter build apk --release` (R8/ProGuard + tối ưu icon font), ký bằng khóa cố định để người dùng cài đè bản mới mà không mất dữ liệu.
3. Tạo phiên bản GitHub Release mới (`v1.0.<run_number>`) kèm file `ChronoGlass-v1.0.<run_number>.apk`.
4. Tự động cập nhật số phiên bản, ngày phát hành và link tải trực tiếp ngay trong `README.md` này (sử dụng `[skip ci]` để tránh vòng lặp vô hạn).
