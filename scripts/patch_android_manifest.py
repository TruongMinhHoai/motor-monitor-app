#!/usr/bin/env python3
"""
Tự động cấu hình AndroidManifest.xml sau khi chạy `flutter create . --platforms=android`:
1. Bật android:usesCleartextTraffic="true" để kết nối HTTP nội bộ tới ESP32 (http://192.168.4.1).
2. Thêm quyền INTERNET và ACCESS_NETWORK_STATE.
3. Đặt tên hiển thị ứng dụng thành "Giám sát Động cơ".
"""
import os
import re

MANIFEST_PATH = os.path.join("android", "app", "src", "main", "AndroidManifest.xml")


def main():
    if not os.path.exists(MANIFEST_PATH):
        raise FileNotFoundError(f"Không tìm thấy {MANIFEST_PATH}")

    with open(MANIFEST_PATH, "r", encoding="utf-8") as f:
        xml = f.read()

    # 1. Thêm quyền INTERNET & ACCESS_NETWORK_STATE nếu chưa có
    perms = [
        '    <uses-permission android:name="android.permission.INTERNET"/>',
        '    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE"/>',
    ]
    for p in perms:
        if p.strip() not in xml:
            xml = xml.replace("<application", f"{p}\n    <application", 1)

    # 2. Bật usesCleartextTraffic="true" cho kết nối HTTP cục bộ ESP32 AP
    if 'android:usesCleartextTraffic' not in xml:
        xml = xml.replace(
            "<application",
            '<application\n        android:usesCleartextTraffic="true"',
            1,
        )

    # 3. Đặt nhãn ứng dụng thân thiện
    xml = re.sub(
        r'android:label="[^"]*"',
        'android:label="Giám sát Động cơ"',
        xml,
        count=1,
    )

    with open(MANIFEST_PATH, "w", encoding="utf-8") as f:
        f.write(xml)
    print(f"[OK] Đã cấu hình {MANIFEST_PATH} cho kết nối ESP32 HTTP nội bộ.")


if __name__ == "__main__":
    main()
