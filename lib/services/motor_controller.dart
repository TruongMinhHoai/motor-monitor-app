import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../models/motor_data.dart';

enum ConnectionStatus {
  disconnected,
  connecting,
  connected,
  reconnecting,
  demo,
}

/// Bộ điều khiển trung tâm quản lý kết nối ESP32 độ trễ thấp,
/// gửi lệnh ngắt Relay ưu tiên cao và ghi/xuất CSV 34 cột.
class MotorMonitorController extends ChangeNotifier {
  static const String defaultIp = '192.168.4.1';
  static const int fastSpectrumBins = 210; // ~0 - 205 Hz (giảm ~60% dung lượng JSON)
  static const int maxTrendPoints = 90;

  // Tách 2 HTTP Client độc lập (Keep-Alive):
  // - _pollClient chỉ đọc /spec
  // - _cmdClient dành riêng cho /ctl (đảm bảo lệnh Dừng khẩn cấp không bao giờ phải xếp hàng)
  http.Client _pollClient = http.Client();
  http.Client _cmdClient = http.Client();

  String _espIp = defaultIp;
  ConnectionStatus _status = ConnectionStatus.disconnected;
  String _statusMessage = 'Hãy kết nối Wi-Fi "ESP32-VIB", sau đó nhấn Kết nối';
  String? _lastError;

  MotorFrame _frame = MotorFrame.empty();
  final List<TrendPoint> _trend = [];
  int _httpRttMs = 0;
  bool _pollBusy = false;
  bool _cmdBusy = false;
  int _consecutiveErrors = 0;
  Timer? _pollTimer;
  Timer? _demoTimer;
  int _demoTick = 0;
  int _demoFaultSim = 0; // 0: Khỏe, 1: Mất cân bằng 1X, 2: Lỏng chân đế 2X

  // Cài đặt hiển thị phổ
  bool _velocityMode = true; // true: mm/s, false: m/s^2
  bool _darkTheme = false;

  // Ghi dữ liệu thực nghiệm CSV 34 cột
  bool _isRecording = false;
  String _recordLabel = 'khoe';
  int _recordTargetFrames = 30; // 0 = không giới hạn
  int _lastRecordedFrameNum = -1;
  final List<CsvRecord> _records = [];
  String? _lastExportPath;

  // Getters
  String get espIp => _espIp;
  ConnectionStatus get status => _status;
  String get statusMessage => _statusMessage;
  String? get lastError => _lastError;
  MotorFrame get frame => _frame;
  List<TrendPoint> get trend => List.unmodifiable(_trend);
  int get httpRttMs => _httpRttMs;
  bool get isConnected =>
      _status == ConnectionStatus.connected || _status == ConnectionStatus.demo;
  bool get isDemo => _status == ConnectionStatus.demo;
  bool get cmdBusy => _cmdBusy;
  bool get velocityMode => _velocityMode;
  bool get darkTheme => _darkTheme;

  bool get isRecording => _isRecording;
  String get recordLabel => _recordLabel;
  int get recordTargetFrames => _recordTargetFrames;
  List<CsvRecord> get records => List.unmodifiable(_records);
  String? get lastExportPath => _lastExportPath;

  void setIp(String ip) {
    final cleaned = ip.trim().replaceFirst(RegExp(r'^https?://'), '').replaceAll('/', '');
    if (cleaned.isNotEmpty) {
      _espIp = cleaned;
      notifyListeners();
    }
  }

  void toggleVelocityMode(bool isVel) {
    if (_velocityMode != isVel) {
      _velocityMode = isVel;
      notifyListeners();
    }
  }

  void toggleDarkTheme() {
    _darkTheme = !_darkTheme;
    notifyListeners();
  }

  void setRecordLabel(String label) {
    _recordLabel = label;
    notifyListeners();
  }

  void setRecordTargetFrames(int target) {
    _recordTargetFrames = target < 0 ? 0 : target;
    notifyListeners();
  }

  void setDemoFaultSim(int fc) {
    _demoFaultSim = fc;
    notifyListeners();
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    return Uri(
      scheme: 'http',
      host: _espIp,
      path: path,
      queryParameters: query,
    );
  }

  /// Kết nối 1 chạm tới IP của ESP32 (mặc định 192.168.4.1)
  Future<void> connect({String? customIp}) async {
    if (customIp != null && customIp.trim().isNotEmpty) {
      setIp(customIp);
    }
    _stopTimers();
    _status = ConnectionStatus.connecting;
    _lastError = null;
    _statusMessage = 'Đang kết nối tới ESP32 ($_espIp)...';
    _consecutiveErrors = 0;
    notifyListeners();

    final sw = Stopwatch()..start();
    try {
      // Thử /ping trước (cực nhanh < 5ms). Nếu firmware cũ chưa có /ping thì fallback sang /spec.
      http.Response res;
      try {
        res = await _pollClient
            .get(_uri('/ping'))
            .timeout(const Duration(milliseconds: 1500));
        if (res.statusCode == 404) {
          res = await _pollClient
              .get(_uri('/spec', {'bins': '$fastSpectrumBins'}))
              .timeout(const Duration(milliseconds: 2000));
        }
      } on TimeoutException {
        rethrow;
      }

      sw.stop();
      if (res.statusCode == 200) {
        _httpRttMs = sw.elapsedMilliseconds;
        _status = ConnectionStatus.connected;
        _statusMessage = 'Đã kết nối ESP32 ($_espIp)';
        notifyListeners();

        // Lấy ngay khung đầu tiên và bắt đầu vòng đọc độ trễ thấp
        await _fetchSpecOnce();
        _startPolling();
      } else {
        throw HttpException('ESP32 phản hồi mã lỗi HTTP ${res.statusCode}');
      }
    } catch (e) {
      _status = ConnectionStatus.disconnected;
      _lastError =
          'Không kết nối được tới $_espIp.\nKiểm tra điện thoại/máy tính đã vào Wi-Fi "ESP32-VIB" chưa (và tắt tạm 4G nếu Android tự chuyển mạng).';
      _statusMessage = 'Kết nối thất bại';
      notifyListeners();
    }
  }

  void disconnect() {
    _stopTimers();
    _isRecording = false;
    _status = ConnectionStatus.disconnected;
    _statusMessage = 'Đã ngắt kết nối';
    _lastError = null;
    notifyListeners();
  }

  /// Chế độ mô phỏng dữ liệu thực tế (xem trước giao diện khi chưa cắm mạch)
  void startDemoMode() {
    _stopTimers();
    _status = ConnectionStatus.demo;
    _statusMessage = 'Đang chạy chế độ Mô phỏng (Demo)';
    _lastError = null;
    _demoTick = 0;
    _frame = _buildDemoFrame(relay: true);
    _pushTrend(_frame);
    notifyListeners();

    _demoTimer = Timer.periodic(const Duration(milliseconds: 900), (_) {
      _demoTick++;
      _frame = _buildDemoFrame(
        relay: _frame.relayOn,
        autoAlarm: _frame.autoAlarm,
        autoTrip: _frame.autoTrip,
        tripped: _frame.tripped,
      );
      _httpRttMs = 14 + (_demoTick % 6);
      _pushTrend(_frame);
      _maybeRecordFrame(_frame);
      notifyListeners();
    });
  }

  void _startPolling() {
    _pollTimer?.cancel();
    // Poll mỗi 350ms, không chồng chéo request để bắt khung mới (1.024s) với độ trễ cực thấp
    _pollTimer = Timer.periodic(const Duration(milliseconds: 350), (_) {
      if (!_pollBusy &&
          (_status == ConnectionStatus.connected ||
              _status == ConnectionStatus.reconnecting)) {
        _fetchSpecOnce();
      }
    });
  }

  Future<void> _fetchSpecOnce() async {
    if (_pollBusy) return;
    _pollBusy = true;
    final sw = Stopwatch()..start();
    try {
      final res = await _pollClient
          .get(_uri('/spec', {'bins': '$fastSpectrumBins'}))
          .timeout(const Duration(milliseconds: 1800));
      sw.stop();

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body) as Map<String, dynamic>;
        final newFrame = MotorFrame.fromJson(decoded);
        final isNewFrame = newFrame.frameCount != _frame.frameCount;

        _frame = newFrame;
        _httpRttMs = sw.elapsedMilliseconds;
        _consecutiveErrors = 0;
        _lastError = null;
        if (_status != ConnectionStatus.connected) {
          _status = ConnectionStatus.connected;
          _statusMessage = 'Đã kết nối ESP32 ($_espIp)';
        }

        if (isNewFrame) {
          _pushTrend(newFrame);
          _maybeRecordFrame(newFrame);
        }
        notifyListeners();
      }
    } catch (_) {
      _consecutiveErrors++;
      if (_consecutiveErrors >= 3 && _status == ConnectionStatus.connected) {
        _status = ConnectionStatus.reconnecting;
        _statusMessage = 'Mất tín hiệu tạm thời, đang tự nối lại...';
        // Tạo lại socket mới phòng trường hợp Wi-Fi vừa chuyển trạng thái
        _pollClient.close();
        _pollClient = http.Client();
        notifyListeners();
      }
    } finally {
      _pollBusy = false;
    }
  }

  void _pushTrend(MotorFrame f) {
    _trend.add(TrendPoint(
      time: DateTime.now(),
      rmsV: f.rmsV,
      rpm: f.rpm,
      faultCode: f.faultCode,
    ));
    if (_trend.length > maxTrendPoints) {
      _trend.removeAt(0);
    }
  }

  // =========================================================================
  // ĐIỀU KHIỂN ƯU TIÊN CAO (/ctl) & DỪNG KHẨN CẤP (E-STOP)
  // =========================================================================

  /// Lệnh DỪNG KHẨN CẤP: Ngắt Relay ngay lập tức, thử lại tối đa 3 lần cho đến khi ESP32 xác nhận rl=0
  Future<bool> emergencyStop() async {
    if (isDemo) {
      _frame = _frame.copyWith(relayOn: false, buzzerOn: false);
      notifyListeners();
      return true;
    }
    for (int attempt = 0; attempt < 3; attempt++) {
      final ok = await sendControl({'dev': 'relay', 'val': '0'});
      if (ok && !_frame.relayOn) return true;
      await Future.delayed(const Duration(milliseconds: 80));
    }
    return !_frame.relayOn;
  }

  Future<bool> toggleRelay(bool turnOn) =>
      sendControl({'dev': 'relay', 'val': turnOn ? '1' : '0'});

  Future<bool> toggleLed(bool turnOn) =>
      sendControl({'dev': 'led', 'val': turnOn ? '1' : '0'});

  Future<bool> toggleBuzzer(bool turnOn) =>
      sendControl({'dev': 'buz', 'val': turnOn ? '1' : '0'});

  Future<bool> resetLatch() => sendControl({'dev': 'reset'});

  Future<bool> setAutoAlarm(bool enabled) =>
      sendControl({'auto': enabled ? '1' : '0'});

  Future<bool> setAutoTrip(bool enabled) =>
      sendControl({'trip': enabled ? '1' : '0'});

  Future<bool> updateThresholds({
    required double alarmMm,
    required double isoAB,
    required double isoBC,
    required double isoCD,
    required int confirmN,
    required double nomRpm,
  }) {
    return sendControl({
      'alarm': alarmMm.toStringAsFixed(2),
      'ab': isoAB.toStringAsFixed(2),
      'bc': isoBC.toStringAsFixed(2),
      'cd': isoCD.toStringAsFixed(2),
      'n': '$confirmN',
      'nom_rpm': nomRpm.toStringAsFixed(0),
    });
  }

  Future<bool> sendControl(Map<String, String> params) async {
    if (isDemo) {
      _applyDemoControl(params);
      return true;
    }
    if (_status == ConnectionStatus.disconnected) return false;

    _cmdBusy = true;
    notifyListeners();
    try {
      final res = await _cmdClient
          .get(_uri('/ctl', params))
          .timeout(const Duration(milliseconds: 1200));
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body) as Map<String, dynamic>;
        _frame = _frame.copyWith(
          relayOn: ((j['rl'] as num?)?.toInt() ?? 0) == 1,
          ledOn: ((j['ld'] as num?)?.toInt() ?? 0) == 1,
          buzzerOn: ((j['bz'] as num?)?.toInt() ?? 0) == 1,
          autoAlarm: ((j['au'] as num?)?.toInt() ?? 1) == 1,
          autoTrip: ((j['pt'] as num?)?.toInt() ?? 1) == 1,
          tripped: ((j['tr'] as num?)?.toInt() ?? 0) == 1,
          machState: (j['ms'] as num?)?.toInt() ?? _frame.machState,
          confirmN: (j['cn'] as num?)?.toInt() ?? _frame.confirmN,
          alarmMm: (j['al'] as num?)?.toDouble() ?? _frame.alarmMm,
          isoAB: (j['ab'] as num?)?.toDouble() ?? _frame.isoAB,
          isoBC: (j['bc'] as num?)?.toDouble() ?? _frame.isoBC,
          isoCD: (j['cd'] as num?)?.toDouble() ?? _frame.isoCD,
          nomRpm: (j['nrpm'] as num?)?.toDouble() ?? _frame.nomRpm,
        );
        notifyListeners();
        return true;
      }
      return false;
    } catch (_) {
      _cmdClient.close();
      _cmdClient = http.Client();
      return false;
    } finally {
      _cmdBusy = false;
      notifyListeners();
    }
  }

  // =========================================================================
  // GHI & XUẤT DỮ LIỆU THỰC NGHIỆM CSV (34 CỘT, UTF-8 BOM)
  // =========================================================================

  void toggleRecording() {
    _isRecording = !_isRecording;
    if (_isRecording) {
      _lastRecordedFrameNum = -1;
    }
    notifyListeners();
  }

  void clearRecords() {
    _records.clear();
    _lastRecordedFrameNum = -1;
    notifyListeners();
  }

  void _maybeRecordFrame(MotorFrame f) {
    if (!_isRecording) return;
    if (f.frameCount == _lastRecordedFrameNum) return;
    _lastRecordedFrameNum = f.frameCount;

    _records.add(CsvRecord(
      timestamp: DateTime.now(),
      label: _recordLabel,
      frame: f,
      httpRttMs: _httpRttMs,
    ));

    if (_recordTargetFrames > 0 && _records.length >= _recordTargetFrames) {
      _isRecording = false;
    }
  }

  /// Xuất toàn bộ bảng ghi ra file CSV UTF-8 BOM (mở chuẩn tiếng Việt trên Excel)
  Future<String?> exportCsvFile() async {
    if (_records.isEmpty) return null;

    final sb = StringBuffer('\uFEFF'); // UTF-8 BOM
    sb.writeln(CsvRecord.csvHeader);
    for (final rec in _records) {
      sb.writeln(rec.toCsvRow());
    }

    Directory? dir;
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      dir = await getDownloadsDirectory() ??
          await getApplicationDocumentsDirectory();
    } else {
      dir = await getExternalStorageDirectory() ??
          await getApplicationDocumentsDirectory();
    }

    final now = DateTime.now();
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}';
    final safeLbl = _recordLabel.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final file = File('${dir.path}${Platform.pathSeparator}vib_${safeLbl}_$stamp.csv');
    await file.writeAsString(sb.toString(), encoding: utf8);
    _lastExportPath = file.path;
    notifyListeners();
    return file.path;
  }

  // =========================================================================
  // HỖ TRỢ MÔ PHỎNG DEMO (TEST GIAO DIỆN KHÔNG CẦN MẠCH)
  // =========================================================================

  void _applyDemoControl(Map<String, String> p) {
    var f = _frame;
    if (p['dev'] == 'relay') {
      final on = p['val'] == '1';
      if (!(on && f.tripped)) {
        f = f.copyWith(relayOn: on);
      }
    } else if (p['dev'] == 'led') {
      f = f.copyWith(ledOn: p['val'] == '1', autoAlarm: false);
    } else if (p['dev'] == 'buz') {
      f = f.copyWith(buzzerOn: p['val'] == '1', autoAlarm: false);
    } else if (p['dev'] == 'reset') {
      f = f.copyWith(tripped: false, machState: 0, ledOn: false, buzzerOn: false);
    }
    if (p.containsKey('auto')) f = f.copyWith(autoAlarm: p['auto'] == '1');
    if (p.containsKey('trip')) f = f.copyWith(autoTrip: p['trip'] == '1');
    if (p.containsKey('n')) {
      f = f.copyWith(confirmN: int.tryParse(p['n']!) ?? f.confirmN);
    }
    if (p.containsKey('alarm')) {
      f = f.copyWith(alarmMm: double.tryParse(p['alarm']!) ?? f.alarmMm);
    }
    if (p.containsKey('ab')) {
      f = f.copyWith(
        isoAB: double.tryParse(p['ab']!) ?? f.isoAB,
        isoBC: double.tryParse(p['bc']!) ?? f.isoBC,
        isoCD: double.tryParse(p['cd']!) ?? f.isoCD,
      );
    }
    _frame = f;
    notifyListeners();
  }

  MotorFrame _buildDemoFrame({
    bool relay = true,
    bool autoAlarm = true,
    bool autoTrip = true,
    bool tripped = false,
  }) {
    final rng = math.Random(_demoTick + 7);
    final rpm = relay ? 1240.0 + rng.nextDouble() * 35.0 : 0.0;
    final f1x = rpm / 60.0;
    const df = 1000.0 / 1024.0;
    const bins = fastSpectrumBins;

    final sx = List<double>.filled(bins, 0.0);
    final sy = List<double>.filled(bins, 0.0);
    final sz = List<double>.filled(bins, 0.0);

    double rmsV = 0.08 + rng.nextDouble() * 0.04;
    int fc = 0;
    int ms = tripped ? 2 : 0;

    if (relay) {
      final amp1x = _demoFaultSim == 1 ? 0.95 : 0.09;
      final amp2x = _demoFaultSim == 2 ? 1.45 : 0.05;
      for (int k = 1; k < bins; k++) {
        final f = k * df;
        final d1 = (f - f1x).abs();
        final d2 = (f - 2 * f1x).abs();
        final n = 0.012 + rng.nextDouble() * 0.015;
        sx[k] = n + amp1x * math.exp(-d1 * d1 * 0.9) + 0.3 * amp2x * math.exp(-d2 * d2 * 0.9);
        sy[k] = n + 0.5 * amp1x * math.exp(-d1 * d1 * 0.9) + amp2x * math.exp(-d2 * d2 * 0.9);
        sz[k] = n * 0.8 + 0.25 * amp2x * math.exp(-d2 * d2 * 0.9);
      }
      if (_demoFaultSim == 1) {
        rmsV = 5.42 + rng.nextDouble() * 0.35;
        fc = 1;
      } else if (_demoFaultSim == 2) {
        rmsV = 5.15 + rng.nextDouble() * 0.30;
        fc = 2;
      } else {
        rmsV = 0.52 + rng.nextDouble() * 0.14;
        fc = 0;
      }
      if (rmsV > _frame.alarmMm) {
        if (autoTrip) {
          tripped = true;
          relay = false;
          ms = 2;
        } else {
          ms = 1;
        }
      }
    }

    final peaks = relay
        ? [
            SpectralPeak(
              freqHz: _demoFaultSim == 2 ? 2 * f1x : f1x,
              accMs2: _demoFaultSim == 0 ? 0.12 : 1.35,
              velMms: _demoFaultSim == 0 ? 0.92 : 5.10,
            ),
            SpectralPeak(
              freqHz: _demoFaultSim == 2 ? f1x : 2 * f1x,
              accMs2: 0.25,
              velMms: 0.98,
            ),
          ]
        : const <SpectralPeak>[];

    return MotorFrame(
      fs: 1000,
      df: df,
      rmsV: rmsV,
      rmsA: rmsV * 0.22,
      overruns: 0,
      i2cErr: 0,
      frameErr: 0,
      frameCount: _demoTick + 1,
      relayOn: relay,
      ledOn: tripped || ms == 1,
      buzzerOn: (tripped || ms == 1) && autoAlarm,
      autoAlarm: autoAlarm,
      autoTrip: autoTrip,
      tripped: tripped,
      machState: ms,
      consecFault: ms > 0 ? _frame.confirmN : 0,
      confirmN: _frame.confirmN,
      noRpmWarn: false,
      alarmMm: _frame.alarmMm,
      isoAB: _frame.isoAB,
      isoBC: _frame.isoBC,
      isoCD: _frame.isoCD,
      nomRpm: _frame.nomRpm,
      mpuAlive: true,
      recoveries: 0,
      faultCode: fc,
      rpm: rpm,
      f1x: f1x,
      fMotor: f1x * 4.4,
      fftTimeUs: 19450,
      jitMinUs: 988,
      jitMaxUs: 1014,
      jitAvgUs: 1000.1,
      jitStdUs: 3.4,
      jitOutliers: 0,
      freeHeap: 218400,
      minFreeHeap: 204120,
      synthMode: false,
      peaks: peaks,
      specX: sx,
      specY: sy,
      specZ: sz,
    );
  }

  void _stopTimers() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _demoTimer?.cancel();
    _demoTimer = null;
  }

  @override
  void dispose() {
    _stopTimers();
    _pollClient.close();
    _cmdClient.close();
    super.dispose();
  }
}
