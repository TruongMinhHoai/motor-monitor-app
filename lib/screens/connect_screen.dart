import 'package:flutter/material.dart';
import '../services/motor_controller.dart';

/// Màn hình kết nối 1 chạm gọn gàng, tối ưu cho cả Điện thoại và Máy tính
class ConnectScreen extends StatefulWidget {
  final MotorMonitorController controller;

  const ConnectScreen({super.key, required this.controller});

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  late final TextEditingController _ipCtrl;
  bool _showAdvanced = false;

  @override
  void initState() {
    super.initState();
    _ipCtrl = TextEditingController(text: widget.controller.espIp);
  }

  @override
  void dispose() {
    _ipCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ctrl = widget.controller;
    final isConnecting = ctrl.status == ConnectionStatus.connecting;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.7)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: cs.primaryContainer,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Icon(
                              Icons.monitor_heart_rounded,
                              color: cs.primary,
                              size: 30,
                            ),
                          ),
                          const SizedBox(width: 14),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Giám sát Động cơ',
                                  style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'ESP32 • MPU6050 • ISO 10816-1',
                                  style: TextStyle(fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Đổi giao diện Sáng / Tối',
                            onPressed: ctrl.toggleDarkTheme,
                            icon: Icon(ctrl.darkTheme
                                ? Icons.light_mode_rounded
                                : Icons.dark_mode_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hướng dẫn kết nối nhanh',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              '1. Vào cài đặt Wi-Fi và kết nối mạng "ESP32-VIB" (mật khẩu: 12345678).\n'
                              '2. Nhấn nút "Kết nối ESP32" bên dưới — ứng dụng tự động nối tới 192.168.4.1.',
                              style: TextStyle(fontSize: 13, height: 1.45),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (ctrl.lastError != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDC2626).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFFDC2626).withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.error_outline_rounded,
                                color: Color(0xFFDC2626),
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  ctrl.lastError!,
                                  style: const TextStyle(
                                    color: Color(0xFFDC2626),
                                    fontSize: 12.5,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      FilledButton.icon(
                        onPressed: isConnecting
                            ? null
                            : () => ctrl.connect(customIp: _ipCtrl.text),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: isConnecting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.wifi_rounded),
                        label: Text(
                          isConnecting
                              ? 'Đang kết nối tới ${_ipCtrl.text}...'
                              : 'Kết nối ESP32 (${_ipCtrl.text})',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: isConnecting ? null : ctrl.startDemoMode,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.play_circle_outline_rounded),
                        label: const Text('Xem thử giao diện (Chế độ Mô phỏng)'),
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: () =>
                            setState(() => _showAdvanced = !_showAdvanced),
                        child: Text(_showAdvanced
                            ? 'Ẩn tùy chỉnh IP'
                            : 'Tùy chỉnh địa chỉ IP ESP32'),
                      ),
                      if (_showAdvanced) ...[
                        const SizedBox(height: 6),
                        TextField(
                          controller: _ipCtrl,
                          decoration: InputDecoration(
                            labelText: 'Địa chỉ IP của ESP32',
                            hintText: '192.168.4.1',
                            prefixIcon: const Icon(Icons.router_rounded),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            isDense: true,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
