import 'dart:math' as math;

/// Thông tin một đỉnh phổ nổi bật (Top-3 Peaks)
class SpectralPeak {
  final double freqHz;
  final double accMs2;
  final double velMms;

  const SpectralPeak({
    required this.freqHz,
    required this.accMs2,
    required this.velMms,
  });

  factory SpectralPeak.fromJsonList(List<dynamic> item) {
    final f = (item.isNotEmpty ? (item[0] as num).toDouble() : 0.0);
    final a = (item.length > 1 ? (item[1] as num).toDouble() : 0.0);
    final v = f >= 1.0 ? (a / (2.0 * math.pi * f)) * 1000.0 : 0.0;
    return SpectralPeak(freqHz: f, accMs2: a, velMms: v);
  }
}

/// Một điểm lịch sử cho đồ thị xu hướng thời gian thực
class TrendPoint {
  final DateTime time;
  final double rmsV;
  final double rpm;
  final int faultCode;

  const TrendPoint({
    required this.time,
    required this.rmsV,
    required this.rpm,
    required this.faultCode,
  });
}

/// Bản ghi 1 khung dữ liệu chuẩn 34 cột để xuất CSV cho báo cáo ĐATN
class CsvRecord {
  final DateTime timestamp;
  final String label;
  final MotorFrame frame;
  final int httpRttMs;

  const CsvRecord({
    required this.timestamp,
    required this.label,
    required this.frame,
    required this.httpRttMs,
  });

  static const String csvHeader =
      'timestamp,label,frame,rpm,f1x_Hz,rmsV_mms,rmsA_ms2,fc,machState,'
      'pk1_Hz,pk1_mms,pk1_ms2,pk2_Hz,pk2_mms,pk2_ms2,pk3_Hz,pk3_mms,pk3_ms2,'
      'i2cErr,frameErr,recoveries,overruns,relay,led,buzzer,'
      'fft_us,jit_min_us,jit_max_us,jit_mean_us,jit_std_us,jit_out_100us,'
      'heap_free,heap_min,http_rtt_ms';

  String toCsvRow() {
    SpectralPeak pk(int idx) => idx < frame.peaks.length
        ? frame.peaks[idx]
        : const SpectralPeak(freqHz: 0, accMs2: 0, velMms: 0);

    final p1 = pk(0);
    final p2 = pk(1);
    final p3 = pk(2);
    final safeLabel = label.replaceAll(',', '_').trim();

    return [
      timestamp.toIso8601String(),
      safeLabel,
      frame.frameCount,
      frame.rpm.toStringAsFixed(1),
      frame.f1x.toStringAsFixed(2),
      frame.rmsV.toStringAsFixed(3),
      frame.rmsA.toStringAsFixed(4),
      frame.faultCode,
      frame.machState,
      p1.freqHz.toStringAsFixed(2),
      p1.velMms.toStringAsFixed(3),
      p1.accMs2.toStringAsFixed(4),
      p2.freqHz.toStringAsFixed(2),
      p2.velMms.toStringAsFixed(3),
      p2.accMs2.toStringAsFixed(4),
      p3.freqHz.toStringAsFixed(2),
      p3.velMms.toStringAsFixed(3),
      p3.accMs2.toStringAsFixed(4),
      frame.i2cErr,
      frame.frameErr,
      frame.recoveries,
      frame.overruns,
      frame.relayOn ? 1 : 0,
      frame.ledOn ? 1 : 0,
      frame.buzzerOn ? 1 : 0,
      frame.fftTimeUs,
      frame.jitMinUs,
      frame.jitMaxUs,
      frame.jitAvgUs.toStringAsFixed(1),
      frame.jitStdUs.toStringAsFixed(2),
      frame.jitOutliers,
      frame.freeHeap,
      frame.minFreeHeap,
      httpRttMs,
    ].join(',');
  }
}

/// Dữ liệu đầy đủ của 1 khung FFT trả về từ API /spec của ESP32
class MotorFrame {
  final int fs;
  final double df;
  final double rmsV;
  final double rmsA;
  final int overruns;
  final int i2cErr;
  final int frameErr;
  final int frameCount;

  final bool relayOn;
  final bool ledOn;
  final bool buzzerOn;
  final bool autoAlarm;
  final bool autoTrip;
  final bool tripped;
  final int machState; // 0: Bình thường, 1: Cảnh báo, 2: Đã ngắt (Chốt), 3: Lỗi cảm biến
  final int consecFault;
  final int confirmN;
  final bool noRpmWarn;

  final double alarmMm;
  final double isoAB;
  final double isoBC;
  final double isoCD;
  final double nomRpm;

  final bool mpuAlive;
  final int recoveries;
  final int faultCode; // 0: OK, 1: Mất cân bằng 1X, 2: Lỏng cơ khí/Lệch trục 2X, 3: Rung bất thường
  final double rpm;
  final double f1x;
  final double fMotor;

  final int fftTimeUs;
  final int jitMinUs;
  final int jitMaxUs;
  final double jitAvgUs;
  final double jitStdUs;
  final int jitOutliers;
  final int freeHeap;
  final int minFreeHeap;
  final bool synthMode;

  final List<SpectralPeak> peaks;
  final List<double> specX; // m/s^2
  final List<double> specY; // m/s^2
  final List<double> specZ; // m/s^2

  const MotorFrame({
    required this.fs,
    required this.df,
    required this.rmsV,
    required this.rmsA,
    required this.overruns,
    required this.i2cErr,
    required this.frameErr,
    required this.frameCount,
    required this.relayOn,
    required this.ledOn,
    required this.buzzerOn,
    required this.autoAlarm,
    required this.autoTrip,
    required this.tripped,
    required this.machState,
    required this.consecFault,
    required this.confirmN,
    required this.noRpmWarn,
    required this.alarmMm,
    required this.isoAB,
    required this.isoBC,
    required this.isoCD,
    required this.nomRpm,
    required this.mpuAlive,
    required this.recoveries,
    required this.faultCode,
    required this.rpm,
    required this.f1x,
    required this.fMotor,
    required this.fftTimeUs,
    required this.jitMinUs,
    required this.jitMaxUs,
    required this.jitAvgUs,
    required this.jitStdUs,
    required this.jitOutliers,
    required this.freeHeap,
    required this.minFreeHeap,
    required this.synthMode,
    required this.peaks,
    required this.specX,
    required this.specY,
    required this.specZ,
  });

  factory MotorFrame.empty() {
    return const MotorFrame(
      fs: 1000,
      df: 0.9766,
      rmsV: 0,
      rmsA: 0,
      overruns: 0,
      i2cErr: 0,
      frameErr: 0,
      frameCount: 0,
      relayOn: false,
      ledOn: false,
      buzzerOn: false,
      autoAlarm: true,
      autoTrip: true,
      tripped: false,
      machState: 0,
      consecFault: 0,
      confirmN: 2,
      noRpmWarn: false,
      alarmMm: 4.50,
      isoAB: 0.71,
      isoBC: 1.80,
      isoCD: 4.50,
      nomRpm: 0,
      mpuAlive: true,
      recoveries: 0,
      faultCode: 0,
      rpm: 0,
      f1x: 0,
      fMotor: 0,
      fftTimeUs: 0,
      jitMinUs: 0,
      jitMaxUs: 0,
      jitAvgUs: 1000,
      jitStdUs: 0,
      jitOutliers: 0,
      freeHeap: 0,
      minFreeHeap: 0,
      synthMode: false,
      peaks: [],
      specX: [],
      specY: [],
      specZ: [],
    );
  }

  factory MotorFrame.fromJson(Map<String, dynamic> j) {
    List<double> parseAxis(String key) {
      final raw = j[key];
      if (raw is! List) return const [];
      return List<double>.generate(
        raw.length,
        (i) => (raw[i] as num).toDouble() / 1000.0,
        growable: false,
      );
    }

    final pkRaw = j['pk'];
    final peaks = <SpectralPeak>[];
    if (pkRaw is List) {
      for (final item in pkRaw) {
        if (item is List) {
          peaks.add(SpectralPeak.fromJsonList(item));
        }
      }
    }

    return MotorFrame(
      fs: (j['fs'] as num?)?.toInt() ?? 1000,
      df: (j['df'] as num?)?.toDouble() ?? 0.9766,
      rmsV: (j['rms_v'] as num?)?.toDouble() ?? 0.0,
      rmsA: (j['rms_a'] as num?)?.toDouble() ?? 0.0,
      overruns: (j['ov'] as num?)?.toInt() ?? 0,
      i2cErr: (j['er'] as num?)?.toInt() ?? 0,
      frameErr: (j['fe'] as num?)?.toInt() ?? 0,
      frameCount: (j['fr'] as num?)?.toInt() ?? 0,
      relayOn: ((j['rl'] as num?)?.toInt() ?? 0) == 1,
      ledOn: ((j['ld'] as num?)?.toInt() ?? 0) == 1,
      buzzerOn: ((j['bz'] as num?)?.toInt() ?? 0) == 1,
      autoAlarm: ((j['au'] as num?)?.toInt() ?? 1) == 1,
      autoTrip: ((j['pt'] as num?)?.toInt() ?? 1) == 1,
      tripped: ((j['tr'] as num?)?.toInt() ?? 0) == 1,
      machState: (j['ms'] as num?)?.toInt() ?? 0,
      consecFault: (j['cf'] as num?)?.toInt() ?? 0,
      confirmN: (j['cn'] as num?)?.toInt() ?? 2,
      noRpmWarn: ((j['nr'] as num?)?.toInt() ?? 0) == 1,
      alarmMm: (j['al'] as num?)?.toDouble() ?? 4.50,
      isoAB: (j['ab'] as num?)?.toDouble() ?? 0.71,
      isoBC: (j['bc'] as num?)?.toDouble() ?? 1.80,
      isoCD: (j['cd'] as num?)?.toDouble() ?? 4.50,
      nomRpm: (j['nrpm'] as num?)?.toDouble() ?? 0.0,
      mpuAlive: ((j['ok'] as num?)?.toInt() ?? 1) == 1,
      recoveries: (j['rc'] as num?)?.toInt() ?? 0,
      faultCode: (j['fc'] as num?)?.toInt() ?? 0,
      rpm: (j['rpm'] as num?)?.toDouble() ?? 0.0,
      f1x: (j['f1x'] as num?)?.toDouble() ?? 0.0,
      fMotor: (j['fm'] as num?)?.toDouble() ?? 0.0,
      fftTimeUs: (j['t_fft'] as num?)?.toInt() ?? 0,
      jitMinUs: (j['j_min'] as num?)?.toInt() ?? 0,
      jitMaxUs: (j['j_max'] as num?)?.toInt() ?? 0,
      jitAvgUs: (j['j_avg'] as num?)?.toDouble() ?? 1000.0,
      jitStdUs: (j['j_std'] as num?)?.toDouble() ?? 0.0,
      jitOutliers: (j['j_out'] as num?)?.toInt() ?? 0,
      freeHeap: (j['hp'] as num?)?.toInt() ?? 0,
      minFreeHeap: (j['hp_min'] as num?)?.toInt() ?? 0,
      synthMode: ((j['syn'] as num?)?.toInt() ?? 0) == 1,
      peaks: peaks,
      specX: parseAxis('x'),
      specY: parseAxis('y'),
      specZ: parseAxis('z'),
    );
  }

  /// Vùng đánh giá ISO 10816-1 Class I
  String get isoZone {
    if (rmsV < isoAB) return 'Vùng A (Tốt)';
    if (rmsV < isoBC) return 'Vùng B (Đạt)';
    if (rmsV < isoCD) return 'Vùng C (Cảnh báo)';
    return 'Vùng D (Nguy hiểm)';
  }

  String get machineStateLabel {
    switch (machState) {
      case 1:
        return 'CẢNH BÁO RUNG';
      case 2:
        return 'ĐÃ NGẮT BẢO VỆ (CHỐT)';
      case 3:
        return 'LỖI CẢM BIẾN MPU6050';
      default:
        return 'VẬN HÀNH BÌNH THƯỜNG';
    }
  }

  String get faultDiagnosisLabel {
    if (!mpuAlive) return 'Mất kết nối I2C với cảm biến MPU6050';
    switch (faultCode) {
      case 1:
        return 'FC1 — Mất cân bằng rotor (đỉnh hài 1X)';
      case 2:
        return 'FC2 — Lỏng cơ khí / Lệch trục (đỉnh hài 2X)';
      case 3:
        return noRpmWarn
            ? 'FC3 — Rung vượt ngưỡng (thiếu xung Encoder)'
            : 'FC3 — Rung bất thường ngoài dải 1X/2X';
      default:
        return 'FC0 — Không phát hiện hư hỏng';
    }
  }

  MotorFrame copyWith({
    bool? relayOn,
    bool? ledOn,
    bool? buzzerOn,
    bool? autoAlarm,
    bool? autoTrip,
    bool? tripped,
    int? machState,
    int? confirmN,
    double? alarmMm,
    double? isoAB,
    double? isoBC,
    double? isoCD,
    double? nomRpm,
  }) {
    return MotorFrame(
      fs: fs,
      df: df,
      rmsV: rmsV,
      rmsA: rmsA,
      overruns: overruns,
      i2cErr: i2cErr,
      frameErr: frameErr,
      frameCount: frameCount,
      relayOn: relayOn ?? this.relayOn,
      ledOn: ledOn ?? this.ledOn,
      buzzerOn: buzzerOn ?? this.buzzerOn,
      autoAlarm: autoAlarm ?? this.autoAlarm,
      autoTrip: autoTrip ?? this.autoTrip,
      tripped: tripped ?? this.tripped,
      machState: machState ?? this.machState,
      consecFault: consecFault,
      confirmN: confirmN ?? this.confirmN,
      noRpmWarn: noRpmWarn,
      alarmMm: alarmMm ?? this.alarmMm,
      isoAB: isoAB ?? this.isoAB,
      isoBC: isoBC ?? this.isoBC,
      isoCD: isoCD ?? this.isoCD,
      nomRpm: nomRpm ?? this.nomRpm,
      mpuAlive: mpuAlive,
      recoveries: recoveries,
      faultCode: faultCode,
      rpm: rpm,
      f1x: f1x,
      fMotor: fMotor,
      fftTimeUs: fftTimeUs,
      jitMinUs: jitMinUs,
      jitMaxUs: jitMaxUs,
      jitAvgUs: jitAvgUs,
      jitStdUs: jitStdUs,
      jitOutliers: jitOutliers,
      freeHeap: freeHeap,
      minFreeHeap: minFreeHeap,
      synthMode: synthMode,
      peaks: peaks,
      specX: specX,
      specY: specY,
      specZ: specZ,
    );
  }
}
