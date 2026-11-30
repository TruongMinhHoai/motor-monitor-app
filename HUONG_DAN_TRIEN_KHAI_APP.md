# HƯỚNG DẪN TRIỂN KHAI ỨNG DỤNG GIÁM SÁT ĐỘNG CƠ (ANDROID & WINDOWS) & NỘI DUNG ĐƯA VÀO BÁO CÁO ĐATN

Tài liệu này gồm 2 phần:
- **Phần I:** Quy trình triển khai thực tế từ A đến Z (nạp firmware, đóng gói file `.apk` cho điện thoại Android và `.exe` cho máy tính Windows, cách vận hành an toàn).
- **Phần II:** Nội dung trình bày chỉnh chu, chuẩn văn phong khóa luận (công cụ sử dụng, kiến trúc phần mềm, kỹ thuật giảm độ trễ, cơ chế bảo vệ 2 lớp) để bạn đưa trực tiếp vào **Chương 3** và **Chương 4** của báo cáo `BaoCao_DATN.docx`.

---

## PHẦN I — HƯỚNG DẪN TRIỂN KHAI THỰC TẾ

### Bước 1: Nạp firmware `dongco.ino` đã tối ưu độ trễ lên ESP32
Mở tệp `dongco/dongco.ino` bằng **Arduino IDE** (hoặc `arduino-cli`) và nạp lên bo mạch ESP32 như bình thường.

Các nâng cấp nhẹ vừa bổ sung (giữ nguyên **100%** tương thích với Web SCADA và báo cáo cũ):
1. `WiFi.setSleep(false);` — Tắt chế độ ngủ modem Wi-Fi của ESP32 để loại bỏ các gai trễ 100–300 ms.
2. Endpoint `/ping` — Phản hồi JSON siêu nhẹ (~70 byte, < 5 ms) giúp App xác nhận kết nối tức thì khi người dùng nhấn **Kết nối**.
3. Tham số tùy chọn `/spec?bins=210` — Chỉ truyền dải phổ hữu ích `0–205 Hz` (vì bộ lọc DLPF của MPU6050 cắt tại `184 Hz`), giảm dung lượng gói tin từ ~12 KB xuống ~4.8 KB (**giảm ~60%**). Khi gọi `/spec` không có tham số, ESP32 vẫn trả đủ 512 bin như cũ.

---

### Bước 2: Đóng gói file cài đặt `.apk` (Điện thoại) và `.exe` (Máy tính)

#### Cách 1: Tự động build bằng GitHub Actions *(Khuyên dùng — không cần cài ~10 GB Android Studio & Visual Studio lên máy)*
1. Tạo một kho lưu trữ (Repository) mới trên GitHub (ví dụ `motor-monitor-app`).
2. Đẩy toàn bộ thư mục `motor_monitor_app/` lên nhánh `main`:
   ```powershell
   cd d:\26_27_HK1\AnhDuong\motor_monitor_app
   git init
   git add .
   git commit -m "Khoi tao ung dung giam sat dong co Flutter"
   git branch -M main
   git remote add origin https://github.com/<ten-tai-khoan>/motor-monitor-app.git
   git push -u origin main
   ```
3. Mở tab **Actions** trên GitHub → chọn workflow **Build Motor Monitor App (Android APK & Windows EXE)**.
4. Chờ khoảng 4–6 phút để GitHub tự động tạo runner Android/Windows, cấu hình `AndroidManifest.xml`, kiểm tra `flutter analyze` và biên dịch bản Release.
5. Ở mục **Artifacts** cuối trang, tải về 2 gói:
   - **`MotorMonitor-Android-APK`** → Chép file `app-release.apk` vào điện thoại Android và cài đặt.
   - **`MotorMonitor-Windows-EXE`** → Giải nén file `MotorMonitor-Windows-x64.zip` trên máy tính Windows và chạy trực tiếp file `motor_monitor_app.exe`.

#### Cách 2: Build trực tiếp trên máy tính Windows (nếu máy đã cài Flutter SDK)
Yêu cầu công cụ: **Flutter SDK (≥ 3.19)**, **Android SDK (API 34+)** (cho `.apk`) và **Visual Studio 2022 với workload Desktop development with C++** (cho `.exe`).

```powershell
cd d:\26_27_HK1\AnhDuong\motor_monitor_app

# 1. Sinh mã nền Android & Windows tương thích đúng phiên bản Flutter trên máy
flutter create . --platforms=android,windows --project-name motor_monitor_app --org com.iuh.motormonitor

# 2. Cấu hình AndroidManifest.xml (bật HTTP cleartext cho 192.168.4.1 & quyền mạng)
python scripts/patch_android_manifest.py

# 3. Tải thư viện & kiểm tra tĩnh
flutter pub get
flutter analyze

# 4. Build file cài đặt Android (.apk)
flutter build apk --release
# -> Đầu ra: build\app\outputs\flutter-apk\app-release.apk

# 5. Build ứng dụng máy tính Windows (.exe)
flutter build windows --release
# -> Đầu ra: build\windows\x64\runner\Release\motor_monitor_app.exe
```

---

### Bước 3: Hướng dẫn vận hành thực tế & Lưu ý kết nối Wi-Fi
1. Cấp nguồn cho mạch giám sát ESP32.
2. Trên điện thoại hoặc máy tính, kết nối vào mạng Wi-Fi **`ESP32-VIB`** (mật khẩu **`12345678`**).
   - *Lưu ý riêng cho điện thoại Android:* Vì Wi-Fi `ESP32-VIB` là mạng nội bộ không có Internet, nếu điện thoại hiện thông báo *"Mạng này không có truy cập Internet — Giữ kết nối?"*, hãy chọn **Giữ kết nối (Keep)** (hoặc tắt tạm dữ liệu di động 4G/5G trong lúc giám sát để hệ điều hành không định tuyến nhầm gói tin `192.168.4.1` ra mạng di động).
3. Mở ứng dụng **Giám sát Động cơ** → nhấn nút **Kết nối ESP32 (192.168.4.1)**.
4. Khi chưa cắm mạch, có thể nhấn **Xem thử giao diện (Chế độ Mô phỏng)** để trình diễn trước hội đồng hoặc kiểm tra bố cục màn hình.

---

## PHẦN II — NỘI DUNG CHUẨN HỌC THUẬT ĐƯA VÀO BÁO CÁO ĐATN (`BaoCao_DATN.docx`)

> Bạn có thể chép trực tiếp nội dung dưới đây vào **Mục 3.x (Thiết kế ứng dụng giám sát đa nền tảng)** của Chương 3 và **Mục 4.x (Triển khai thực tế ứng dụng trên Điện thoại & Máy tính)** của Chương 4.

### 1. Bảng tổng hợp công cụ và công nghệ sử dụng

| Hạng mục | Công cụ / Công nghệ | Phiên bản / Cấu hình | Vai trò trong hệ thống |
| :--- | :--- | :--- | :--- |
| **Framework đa nền tảng** | **Flutter (Google)** | SDK ≥ 3.19 (Material 3) | Xây dựng 1 mã nguồn duy nhất biên dịch ra ứng dụng gốc (Native) cho cả Android (`.apk`) và Windows (`.exe`). |
| **Ngôn ngữ lập trình** | **Dart** | SDK ≥ 3.3 | Lập trình bất đồng bộ (`async/await`), quản lý trạng thái (`ChangeNotifier`) và xử lý đồ họa 2D. |
| **Truyền thông mạng** | **HTTP REST + Keep-Alive (`package:http`)** | HTTP/1.1 trên Wi-Fi AP `192.168.4.1` | Giao tiếp trực tiếp với ESP32 qua 3 endpoint `/ping`, `/spec?bins=210`, `/ctl`. |
| **Đồ họa thời gian thực** | **Flutter `CustomPainter` (Skia/Impeller GPU)** | 60 FPS | Vẽ đồng hồ Gauge ISO 10816-1, phổ FFT 3 trục kèm vạch hài `1X/2X` và đồ thị xu hướng `RMSv` không giật lag. |
| **Lưu trữ thực nghiệm** | **`path_provider` + `dart:io`** | Xuất CSV 34 cột (UTF-8 BOM) | Ghi và xuất tệp dữ liệu thực nghiệm trực tiếp vào bộ nhớ điện thoại/máy tính, tương thích 100% với kịch bản Python `analyze_experiment_csv.py`. |
| **Tự động hóa biên dịch** | **GitHub Actions CI/CD** | `ubuntu-latest` & `windows-latest` | Tự động kiểm tra tĩnh (`flutter analyze`), vá cấu hình mạng nội bộ Android và đóng gói song song `.apk` + `.exe`. |

### 2. Kiến trúc phần mềm ứng dụng và thiết kế thích nghi (Adaptive UI)
Ứng dụng được tổ chức theo mô hình 3 lớp rõ ràng:
- **Lớp mô hình dữ liệu (`lib/models/motor_data.dart`):** Định nghĩa cấu trúc `MotorFrame`, `SpectralPeak`, `TrendPoint`, `CsvRecord` ánh xạ trực tiếp toàn bộ 38 trường JSON từ firmware ESP32 và chuẩn hóa định dạng xuất CSV 34 cột có ký tự BOM (`\uFEFF`) để mở chuẩn tiếng Việt trên Microsoft Excel.
- **Lớp dịch vụ truyền thông & điều khiển (`lib/services/motor_controller.dart`):** Quản lý vòng đời kết nối, tự động nhận diện ESP32 tại địa chỉ mặc định `192.168.4.1`, tự động khôi phục kết nối khi nhiễu sóng ngắn hạn, và tách biệt luồng dữ liệu giám sát với luồng lệnh điều khiển khẩn cấp.
- **Lớp giao diện thích nghi (`lib/screens/`, `lib/widgets/charts.dart`):** Tự động nhận diện kích thước màn hình (`breakpoint = 960 px`):
  - **Phiên bản Máy tính (Windows `.exe`):** Sử dụng thanh điều hướng dọc (`NavigationRail`), lưới 6 thẻ KPI trên cùng một hàng, bố trí song song đồng hồ ISO Gauge và phổ FFT 3 trục, kèm nút **DỪNG KHẨN CẤP** cố định trên thanh tiêu đề.
  - **Phiên bản Điện thoại (Android `.apk`):** Sử dụng thanh điều hướng dưới đáy (`NavigationBar`) 3 thẻ (*Giám sát*, *Điều khiển*, *Thực nghiệm*), tối ưu thao tác một tay và đặt thanh cảnh báo + nút **DỪNG KHẨN CẤP (NGẮT RELAY)** ngay đầu màn hình.

### 3. Các kỹ thuật tối ưu độ trễ và đảm bảo an toàn ngắt Relay

Để đáp ứng đồng thời hai yêu cầu **truyền dữ liệu mượt với độ trễ thấp** và **ngắt động cơ kịp thời khi rung nặng**, hệ thống áp dụng 4 giải pháp kỹ thuật đồng bộ giữa Firmware và App:

1. **Tắt chế độ ngủ modem Wi-Fi trên ESP32 (`WiFi.setSleep(false)`):** Loại bỏ độ trễ đánh thức bộ thu phát sóng (thường gây gai trễ 100–300 ms trên ESP32 ở chế độ AP mặc định).
2. **Cắt dải phổ truyền tải theo giới hạn vật lý (`/spec?bins=210`):** Do cảm biến MPU6050 sử dụng bộ lọc thông thấp phần cứng `DLPF = 184 Hz`, phần phổ từ `205–500 Hz` không chứa thông tin chẩn đoán hữu ích. Tham số `?bins=210` giúp giảm số phần tử truyền từ `3 × 512 = 1536` xuống `3 × 210 = 630` điểm (~60% dung lượng gói JSON), giảm thời gian đóng gói trên ESP32 và giảm thời gian truyền HTTP RTT.
3. **Tách đôi kênh HTTP Keep-Alive (`_pollClient` và `_cmdClient`) & chống chồng gói:**
   - Kênh `_pollClient` đọc `/spec?bins=210` theo cơ chế không chồng chéo (chỉ gửi yêu cầu mới khi yêu cầu trước đã hoàn tất), duy trì kết nối TCP mở liên tục để loại bỏ chi phí bắt tay TCP lặp lại.
   - Kênh `_cmdClient` dành riêng cho lệnh `/ctl`. Nhờ đó, khi người dùng nhấn **DỪNG KHẨN CẤP (NGẮT RELAY)**, lệnh `/ctl?dev=relay&val=0` được gửi đi ngay lập tức mà **không bị chặn** bởi gói tin phổ FFT đang tải; ứng dụng đồng thời tự động thử lại tối đa 3 lần (cách nhau 80 ms) cho đến khi nhận xác nhận `rl = 0` từ ESP32.
4. **Cơ chế bảo vệ an toàn 2 lớp (Fail-Safe):**
   - **Lớp 1 (Bảo vệ phần cứng độc lập trên ESP32):** Firmware duy trì bộ máy trạng thái bảo vệ (`autoTrip = true`, xác nhận liên tiếp `confirmN = 2` khung vượt ngưỡng `alarmMm`). Khi động cơ rung quá nặng, ESP32 tự động ngắt Relay (`GPIO 27`) và chốt khóa an toàn (`tripped = true`) **ngay cả khi điện thoại/máy tính mất kết nối Wi-Fi hoặc chưa mở ứng dụng**.
   - **Lớp 2 (Can thiệp chủ động từ App):** Người vận hành có thể nhấn nút **DỪNG KHẨN CẤP** từ xa bất kỳ lúc nào, đồng thời chỉ có thể bật lại động cơ sau khi xử lý xong sự cố cơ khí và nhấn **Reset Chốt (Latch)**.
