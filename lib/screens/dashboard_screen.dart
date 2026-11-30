import 'package:flutter/material.dart';
import '../models/motor_data.dart';
import '../services/motor_controller.dart';
import '../widgets/charts.dart';

/// Màn hình giám sát chính — tự động thích nghi bố cục cho:
/// - Máy tính (Desktop >= 960px): NavigationRail + lưới 2 cột rộng rãi
/// - Điện thoại (Mobile < 960px): NavigationBar 3 tab gọn gàng, 1 chạm
class DashboardScreen extends StatefulWidget {
  final MotorMonitorController controller;

  const DashboardScreen({super.key, required this.controller});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _tabIndex = 0;

  // Controllers cho form chỉnh ngưỡng
  late TextEditingController _alarmCtrl;
  late TextEditingController _abCtrl;
  late TextEditingController _bcCtrl;
  late TextEditingController _cdCtrl;
  late TextEditingController _nCtrl;
  late TextEditingController _nomRpmCtrl;
  late TextEditingController _labelCtrl;
  late TextEditingController _targetFramesCtrl;
  bool _thresholdsInitialized = false;

  @override
  void initState() {
    super.initState();
    final f = widget.controller.frame;
    _alarmCtrl = TextEditingController(text: f.alarmMm.toStringAsFixed(2));
    _abCtrl = TextEditingController(text: f.isoAB.toStringAsFixed(2));
    _bcCtrl = TextEditingController(text: f.isoBC.toStringAsFixed(2));
    _cdCtrl = TextEditingController(text: f.isoCD.toStringAsFixed(2));
    _nCtrl = TextEditingController(text: '${f.confirmN}');
    _nomRpmCtrl = TextEditingController(text: f.nomRpm.toStringAsFixed(0));
    _labelCtrl = TextEditingController(text: widget.controller.recordLabel);
    _targetFramesCtrl =
        TextEditingController(text: '${widget.controller.recordTargetFrames}');
  }

  @override
  void dispose() {
    _alarmCtrl.dispose();
    _abCtrl.dispose();
    _bcCtrl.dispose();
    _cdCtrl.dispose();
    _nCtrl.dispose();
    _nomRpmCtrl.dispose();
    _labelCtrl.dispose();
    _targetFramesCtrl.dispose();
    super.dispose();
  }

  void _syncThresholdsOnce(MotorFrame f) {
    if (_thresholdsInitialized || f.frameCount == 0) return;
    _thresholdsInitialized = true;
    _alarmCtrl.text = f.alarmMm.toStringAsFixed(2);
    _abCtrl.text = f.isoAB.toStringAsFixed(2);
    _bcCtrl.text = f.isoBC.toStringAsFixed(2);
    _cdCtrl.text = f.isoCD.toStringAsFixed(2);
    _nCtrl.text = '${f.confirmN}';
    _nomRpmCtrl.text = f.nomRpm.toStringAsFixed(0);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final f = ctrl.frame;
    _syncThresholdsOnce(f);

    final isDesktop = MediaQuery.of(context).size.width >= 960;

    final bodyContent = IndexedStack(
      index: _tabIndex,
      children: [
        _buildMonitorTab(context, isDesktop),
        _buildControlTab(context, isDesktop),
        _buildExperimentTab(context, isDesktop),
      ],
    );

    return Scaffold(
      appBar: _buildAppBar(context, isDesktop),
      body: isDesktop
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: _tabIndex,
                  onDestinationSelected: (i) => setState(() => _tabIndex = i),
                  labelType: NavigationRailLabelType.all,
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.speed_outlined),
                      selectedIcon: Icon(Icons.speed_rounded),
                      label: Text('Giám sát'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.tune_outlined),
                      selectedIcon: Icon(Icons.tune_rounded),
                      label: Text('Điều khiển'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.table_chart_outlined),
                      selectedIcon: Icon(Icons.table_chart_rounded),
                      label: Text('Thực nghiệm'),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: bodyContent),
              ],
            )
          : bodyContent,
      bottomNavigationBar: isDesktop
          ? null
          : NavigationBar(
              selectedIndex: _tabIndex,
              onDestinationSelected: (i) => setState(() => _tabIndex = i),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.speed_outlined),
                  selectedIcon: Icon(Icons.speed_rounded),
                  label: 'Giám sát',
                ),
                NavigationDestination(
                  icon: Icon(Icons.tune_outlined),
                  selectedIcon: Icon(Icons.tune_rounded),
                  label: 'Điều khiển',
                ),
                NavigationDestination(
                  icon: Icon(Icons.table_chart_outlined),
                  selectedIcon: Icon(Icons.table_chart_rounded),
                  label: 'Thực nghiệm',
                ),
              ],
            ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context, bool isDesktop) {
    final ctrl = widget.controller;
    final f = ctrl.frame;
    final stateColor = _stateColor(f.machState);

    return AppBar(
      titleSpacing: 16,
      title: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: ctrl.status == ConnectionStatus.reconnecting
                  ? Colors.orange
                  : stateColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              ctrl.isDemo ? 'Giám sát Động cơ (Demo)' : 'Giám sát Động cơ',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
            ),
          ),
          if (isDesktop) ...[
            const SizedBox(width: 12),
            _StatusChip(
              label: '${ctrl.httpRttMs} ms • Khung #${f.frameCount}',
              color: Theme.of(context).colorScheme.primary,
            ),
          ],
        ],
      ),
      actions: [
        // Nút DỪNG KHẨN CẤP luôn có sẵn trên AppBar ở Desktop
        if (isDesktop)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.icon(
              onPressed: f.relayOn ? () => _triggerEStop(context) : null,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.power_settings_new_rounded, size: 18),
              label: const Text(
                'DỪNG KHẨN CẤP',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        IconButton(
          tooltip: 'Giao diện Sáng / Tối',
          onPressed: ctrl.toggleDarkTheme,
          icon: Icon(ctrl.darkTheme
              ? Icons.light_mode_rounded
              : Icons.dark_mode_rounded),
        ),
        IconButton(
          tooltip: 'Ngắt kết nối',
          onPressed: ctrl.disconnect,
          icon: const Icon(Icons.logout_rounded),
        ),
      ],
    );
  }

  // ===========================================================================
  // TAB 1: GIÁM SÁT THỜI GIAN THỰC
  // ===========================================================================
  Widget _buildMonitorTab(BuildContext context, bool isDesktop) {
    final ctrl = widget.controller;
    final f = ctrl.frame;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildSafetyBanner(context),
        if (ctrl.isDemo) ...[
          const SizedBox(height: 10),
          _buildDemoSimBar(context),
        ],
        const SizedBox(height: 12),
        _buildKpiGrid(context, isDesktop),
        const SizedBox(height: 12),
        if (isDesktop)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 4, child: IsoGaugeCard(frame: f)),
              const SizedBox(width: 12),
              Expanded(
                flex: 6,
                child: FftSpectrumCard(
                  frame: f,
                  velocityMode: ctrl.velocityMode,
                  onModeChanged: ctrl.toggleVelocityMode,
                ),
              ),
            ],
          )
        else ...[
          IsoGaugeCard(frame: f),
          const SizedBox(height: 12),
          FftSpectrumCard(
            frame: f,
            velocityMode: ctrl.velocityMode,
            onModeChanged: ctrl.toggleVelocityMode,
          ),
        ],
        const SizedBox(height: 12),
        TrendChartCard(
          trend: ctrl.trend,
          alarmMm: f.alarmMm,
          isoBC: f.isoBC,
        ),
      ],
    );
  }

  Widget _buildSafetyBanner(BuildContext context) {
    final ctrl = widget.controller;
    final f = ctrl.frame;
    final color = _stateColor(f.machState);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 1.3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_stateIcon(f.machState), color: color, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      f.machineStateLabel,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      f.faultDiagnosisLabel,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ],
                ),
              ),
              if (f.tripped)
                FilledButton.icon(
                  onPressed: ctrl.cmdBusy ? null : ctrl.resetLatch,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0EA5E9),
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.lock_open_rounded, size: 18),
                  label: const Text('Reset Chốt'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: f.relayOn ? () => _triggerEStop(context) : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: const Icon(Icons.power_settings_new_rounded),
                  label: Text(
                    f.relayOn
                        ? 'DỪNG KHẨN CẤP (NGẮT RELAY)'
                        : 'ĐỘNG CƠ ĐANG NGẮT (RELAY OFF)',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              if (!f.relayOn && !f.tripped)
                FilledButton.tonalIcon(
                  onPressed: ctrl.cmdBusy ? null : () => ctrl.toggleRelay(true),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Bật Relay'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDemoSimBar(BuildContext context) {
    final ctrl = widget.controller;
    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.secondaryContainer.withValues(alpha: 0.5),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('Giả lập sự cố:',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
            ActionChip(
              label: const Text('Động cơ khỏe'),
              onPressed: () => ctrl.setDemoFaultSim(0),
            ),
            ActionChip(
              label: const Text('Mất cân bằng (1X)'),
              onPressed: () => ctrl.setDemoFaultSim(1),
            ),
            ActionChip(
              label: const Text('Lỏng chân đế (2X)'),
              onPressed: () => ctrl.setDemoFaultSim(2),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKpiGrid(BuildContext context, bool isDesktop) {
    final ctrl = widget.controller;
    final f = ctrl.frame;
    final topPk = f.peaks.isNotEmpty
        ? '${f.peaks.first.freqHz.toStringAsFixed(1)} Hz'
        : '--';
    final topPkSub = f.peaks.isNotEmpty
        ? '${f.peaks.first.velMms.toStringAsFixed(2)} mm/s'
        : 'Chưa có đỉnh';

    final cards = [
      _KpiTile(
        title: 'Vận tốc rung (RMSv)',
        value: '${f.rmsV.toStringAsFixed(2)} mm/s',
        subtitle: f.isoZone,
        icon: Icons.vibration_rounded,
        accent: _stateColor(f.machState),
      ),
      _KpiTile(
        title: 'Gia tốc rung (RMSa)',
        value: '${f.rmsA.toStringAsFixed(3)} m/s²',
        subtitle: '3 trục X/Y/Z',
        icon: Icons.waves_rounded,
        accent: const Color(0xFF0EA5E9),
      ),
      _KpiTile(
        title: 'Tốc độ trục (RPM)',
        value: f.rpm.toStringAsFixed(0),
        subtitle: '1X = ${f.f1x.toStringAsFixed(1)} Hz',
        icon: Icons.rotate_right_rounded,
        accent: const Color(0xFF6366F1),
      ),
      _KpiTile(
        title: 'Đỉnh phổ nổi bật',
        value: topPk,
        subtitle: topPkSub,
        icon: Icons.show_chart_rounded,
        accent: const Color(0xFFF59E0B),
      ),
      _KpiTile(
        title: 'Relay Động cơ',
        value: f.relayOn ? 'ĐANG CHẠY' : 'ĐÃ NGẮT',
        subtitle: f.autoTrip ? 'Tự ngắt: BẬT' : 'Tự ngắt: TẮT',
        icon: Icons.power_rounded,
        accent: f.relayOn ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
      ),
      _KpiTile(
        title: 'Độ trễ truyền',
        value: '${ctrl.httpRttMs} ms',
        subtitle: 'FFT: ${(f.fftTimeUs / 1000.0).toStringAsFixed(1)} ms',
        icon: Icons.bolt_rounded,
        accent: const Color(0xFF14B8A6),
      ),
    ];

    return GridView.count(
      crossAxisCount: isDesktop ? 6 : 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: isDesktop ? 1.55 : 1.75,
      children: cards,
    );
  }

  // ===========================================================================
  // TAB 2: ĐIỀU KHIỂN THIẾT BỊ & CẤU HÌNH BẢO VỆ
  // ===========================================================================
  Widget _buildControlTab(BuildContext context, bool isDesktop) {
    final ctrl = widget.controller;
    final f = ctrl.frame;
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6)),
          ),
          child: Column(
            children: [
              const ListTile(
                title: Text('Điều khiển ngõ ra & Cơ chế bảo vệ',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                    'ESP32 tự động ngắt Relay khi rung vượt ngưỡng liên tiếp đủ N khung'),
              ),
              SwitchListTile(
                title: const Text('Relay Động cơ (GPIO 27)'),
                subtitle: Text(f.tripped
                    ? 'Đang bị khóa bởi chốt bảo vệ — nhấn Reset Chốt để mở'
                    : (f.relayOn ? 'Đang cấp điện động cơ' : 'Đã ngắt động cơ')),
                value: f.relayOn,
                onChanged:
                    (ctrl.cmdBusy || f.tripped) ? null : ctrl.toggleRelay,
              ),
              SwitchListTile(
                title: const Text('Tự động bảo vệ ngắt Relay (Auto-Trip)'),
                subtitle: const Text(
                    'Bật khi vận hành thực tế; tắt khi cần đo thí nghiệm T6–T8 liên tục'),
                value: f.autoTrip,
                onChanged: ctrl.cmdBusy ? null : ctrl.setAutoTrip,
              ),
              SwitchListTile(
                title: const Text('Tự động cảnh báo Đèn + Còi (Auto-Alarm)'),
                value: f.autoAlarm,
                onChanged: ctrl.cmdBusy ? null : ctrl.setAutoAlarm,
              ),
              SwitchListTile(
                title: const Text('Đèn LED cảnh báo (GPIO 26)'),
                value: f.ledOn,
                onChanged: ctrl.cmdBusy ? null : ctrl.toggleLed,
              ),
              SwitchListTile(
                title: const Text('Còi báo động (GPIO 25)'),
                value: f.buzzerOn,
                onChanged: ctrl.cmdBusy ? null : ctrl.toggleBuzzer,
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed:
                            ctrl.cmdBusy ? null : () => _triggerEStop(context),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFDC2626),
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.power_settings_new_rounded),
                        label: const Text('Ngắt Relay khẩn cấp'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: ctrl.cmdBusy ? null : ctrl.resetLatch,
                        icon: const Icon(Icons.lock_open_rounded),
                        label: const Text('Reset Chốt (Latch)'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Cấu hình ngưỡng ISO 10816-1 Class I & Xác nhận lỗi',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _numField('Ngưỡng ngắt Alarm (mm/s)', _alarmCtrl),
                    _numField('Số khung xác nhận N', _nCtrl),
                    _numField('Vùng A/B (mm/s)', _abCtrl),
                    _numField('Vùng B/C (mm/s)', _bcCtrl),
                    _numField('Vùng C/D (mm/s)', _cdCtrl),
                    _numField('RPM dự phòng (0 = tắt)', _nomRpmCtrl),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: ctrl.cmdBusy ? null : () => _saveThresholds(context),
                  icon: const Icon(Icons.save_rounded),
                  label: const Text('Lưu cấu hình xuống ESP32'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // TAB 3: GHI DỮ LIỆU THỰC NGHIỆM CSV (34 CỘT) & CHẨN ĐOÁN HỆ THỐNG
  // ===========================================================================
  Widget _buildExperimentTab(BuildContext context, bool isDesktop) {
    final ctrl = widget.controller;
    final f = ctrl.frame;
    final cs = Theme.of(context).colorScheme;

    const quickLabels = [
      'khoe',
      'mat_can_bang_m1',
      'mat_can_bang_m2',
      'mat_can_bang_m3',
      'long_co_khi_lech_truc',
      'rung_ngoai_FC3',
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Ghi dữ liệu thực nghiệm (CSV 34 cột)',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    const Spacer(),
                    Chip(
                      label: Text('Đã ghi: ${ctrl.records.length} khung'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: quickLabels.map((lbl) {
                    return ChoiceChip(
                      label: Text(lbl),
                      selected: ctrl.recordLabel == lbl,
                      onSelected: (_) {
                        _labelCtrl.text = lbl;
                        ctrl.setRecordLabel(lbl);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: 240,
                      child: TextField(
                        controller: _labelCtrl,
                        onChanged: ctrl.setRecordLabel,
                        decoration: const InputDecoration(
                          labelText: 'Nhãn thí nghiệm (label)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 200,
                      child: TextField(
                        controller: _targetFramesCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (v) =>
                            ctrl.setRecordTargetFrames(int.tryParse(v) ?? 0),
                        decoration: const InputDecoration(
                          labelText: 'Tự dừng sau (0 = không)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      onPressed: ctrl.toggleRecording,
                      style: FilledButton.styleFrom(
                        backgroundColor: ctrl.isRecording
                            ? const Color(0xFFDC2626)
                            : cs.primary,
                      ),
                      icon: Icon(ctrl.isRecording
                          ? Icons.stop_rounded
                          : Icons.fiber_manual_record_rounded),
                      label: Text(
                          ctrl.isRecording ? 'Dừng ghi' : 'Bắt đầu ghi khung'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: ctrl.records.isEmpty
                          ? null
                          : () => _exportCsv(context),
                      icon: const Icon(Icons.download_rounded),
                      label: const Text('Xuất file CSV (UTF-8 BOM)'),
                    ),
                    OutlinedButton.icon(
                      onPressed:
                          ctrl.records.isEmpty ? null : ctrl.clearRecords,
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: const Text('Xóa bộ đệm'),
                    ),
                  ],
                ),
                if (ctrl.lastExportPath != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    'File CSV gần nhất: ${ctrl.lastExportPath}',
                    style: TextStyle(fontSize: 12, color: cs.primary),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Thông số hiệu năng Firmware ESP32 (T1 / T10)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    _InfoKV('FFT 3 trục', '${f.fftTimeUs} µs'),
                    _InfoKV('Jitter Min/Max', '${f.jitMinUs} / ${f.jitMaxUs} µs'),
                    _InfoKV('Jitter Mean ± SD',
                        '${f.jitAvgUs.toStringAsFixed(1)} ± ${f.jitStdUs.toStringAsFixed(2)} µs'),
                    _InfoKV('Mẫu lệch >100µs', '${f.jitOutliers}'),
                    _InfoKV('Lỗi I2C / Phục hồi', '${f.i2cErr} / ${f.recoveries}'),
                    _InfoKV('Buffer Overruns', '${f.overruns}'),
                    _InfoKV('Heap trống / Min',
                        '${(f.freeHeap / 1024).toStringAsFixed(1)} / ${(f.minFreeHeap / 1024).toStringAsFixed(1)} KB'),
                    _InfoKV('HTTP RTT', '${ctrl.httpRttMs} ms'),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // HELPERS
  // ===========================================================================
  Widget _numField(String label, TextEditingController ctrl) {
    return SizedBox(
      width: 190,
      child: TextField(
        controller: ctrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }

  Future<void> _triggerEStop(BuildContext context) async {
    final ok = await widget.controller.emergencyStop();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? 'ĐÃ NGẮT RELAY ĐỘNG CƠ KHẨN CẤP!'
            : 'Không nhận được xác nhận từ ESP32 — hãy kiểm tra Wi-Fi hoặc ngắt nguồn trực tiếp!'),
        backgroundColor: ok ? const Color(0xFFDC2626) : Colors.orange,
      ),
    );
  }

  Future<void> _saveThresholds(BuildContext context) async {
    final ok = await widget.controller.updateThresholds(
      alarmMm: double.tryParse(_alarmCtrl.text) ?? 4.5,
      isoAB: double.tryParse(_abCtrl.text) ?? 0.71,
      isoBC: double.tryParse(_bcCtrl.text) ?? 1.80,
      isoCD: double.tryParse(_cdCtrl.text) ?? 4.50,
      confirmN: int.tryParse(_nCtrl.text) ?? 2,
      nomRpm: double.tryParse(_nomRpmCtrl.text) ?? 0,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? 'Đã cập nhật ngưỡng bảo vệ xuống ESP32.'
            : 'Cập nhật thất bại — kiểm tra kết nối ESP32.'),
      ),
    );
  }

  Future<void> _exportCsv(BuildContext context) async {
    final path = await widget.controller.exportCsvFile();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(path != null
            ? 'Đã lưu CSV tại: $path'
            : 'Chưa có dữ liệu để xuất.'),
      ),
    );
  }

  Color _stateColor(int ms) {
    switch (ms) {
      case 1:
        return const Color(0xFFF59E0B);
      case 2:
        return const Color(0xFFDC2626);
      case 3:
        return const Color(0xFF9333EA);
      default:
        return const Color(0xFF16A34A);
    }
  }

  IconData _stateIcon(int ms) {
    switch (ms) {
      case 1:
        return Icons.warning_amber_rounded;
      case 2:
        return Icons.gpp_bad_rounded;
      case 3:
        return Icons.sensors_off_rounded;
      default:
        return Icons.verified_user_rounded;
    }
  }
}

class _KpiTile extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color accent;

  const _KpiTile({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.55)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(icon, size: 17, color: accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                  ),
                ),
              ],
            ),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _InfoKV extends StatelessWidget {
  final String k;
  final String v;

  const _InfoKV(this.k, this.v);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(k, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
          const SizedBox(height: 2),
          Text(v,
              style:
                  const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
