import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/motor_data.dart';

/// ============================================================================
/// 1. ĐỒNG HỒ GAUGE ISO 10816-1 CLASS I (60FPS CUSTOM PAINTER)
/// ============================================================================
class IsoGaugeCard extends StatelessWidget {
  final MotorFrame frame;

  const IsoGaugeCard({super.key, required this.frame});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final zoneColor = _zoneColor(frame);

    return Card(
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
                  'Đánh giá ISO 10816-1 (Class I)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: zoneColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    frame.isoZone,
                    style: TextStyle(
                      color: zoneColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 160,
              width: double.infinity,
              child: CustomPaint(
                painter: _IsoGaugePainter(
                  rmsV: frame.rmsV,
                  ab: frame.isoAB,
                  bc: frame.isoBC,
                  cd: frame.isoCD,
                  textColor: cs.onSurface,
                  subColor: cs.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                _LegendDot(
                    color: const Color(0xFF16A34A),
                    label: 'A < ${frame.isoAB.toStringAsFixed(2)}'),
                _LegendDot(
                    color: const Color(0xFF0EA5E9),
                    label: 'B < ${frame.isoBC.toStringAsFixed(2)}'),
                _LegendDot(
                    color: const Color(0xFFF59E0B),
                    label: 'C < ${frame.isoCD.toStringAsFixed(2)}'),
                _LegendDot(
                    color: const Color(0xFFDC2626),
                    label: 'D ≥ ${frame.isoCD.toStringAsFixed(2)} mm/s'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _zoneColor(MotorFrame f) {
    if (f.rmsV < f.isoAB) return const Color(0xFF16A34A);
    if (f.rmsV < f.isoBC) return const Color(0xFF0EA5E9);
    if (f.rmsV < f.isoCD) return const Color(0xFFF59E0B);
    return const Color(0xFFDC2626);
  }
}

class _IsoGaugePainter extends CustomPainter {
  final double rmsV;
  final double ab;
  final double bc;
  final double cd;
  final Color textColor;
  final Color subColor;

  _IsoGaugePainter({
    required this.rmsV,
    required this.ab,
    required this.bc,
    required this.cd,
    required this.textColor,
    required this.subColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final maxScale = math.max(cd * 1.6, 6.0);
    final center = Offset(size.width / 2, size.height - 18);
    final radius = math.min(size.width / 2 - 20, size.height - 28);
    const strokeW = 18.0;

    final rect = Rect.fromCircle(center: center, radius: radius);

    void drawArc(double vStart, double vEnd, Color color) {
      final a1 = math.pi + (vStart / maxScale).clamp(0.0, 1.0) * math.pi;
      final a2 = math.pi + (vEnd / maxScale).clamp(0.0, 1.0) * math.pi;
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, a1, a2 - a1, false, paint);
    }

    drawArc(0, ab, const Color(0xFF16A34A));
    drawArc(ab, bc, const Color(0xFF0EA5E9));
    drawArc(bc, cd, const Color(0xFFF59E0B));
    drawArc(cd, maxScale, const Color(0xFFDC2626));

    // Kim đồng hồ
    final angle = math.pi + (rmsV / maxScale).clamp(0.0, 1.0) * math.pi;
    final needleEnd = Offset(
      center.dx + (radius - 14) * math.cos(angle),
      center.dy + (radius - 14) * math.sin(angle),
    );
    final needlePaint = Paint()
      ..color = textColor
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(center, needleEnd, needlePaint);
    canvas.drawCircle(center, 6.5, Paint()..color = textColor);

    // Giá trị RMSv trung tâm
    final tpVal = TextPainter(
      text: TextSpan(
        text: rmsV.toStringAsFixed(2),
        style: TextStyle(
          color: textColor,
          fontSize: 28,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tpVal.paint(
      canvas,
      Offset(center.dx - tpVal.width / 2, center.dy - 58),
    );

    final tpUnit = TextPainter(
      text: TextSpan(
        text: 'mm/s RMS (10–180 Hz)',
        style: TextStyle(color: subColor, fontSize: 11.5),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tpUnit.paint(
      canvas,
      Offset(center.dx - tpUnit.width / 2, center.dy - 26),
    );
  }

  @override
  bool shouldRepaint(covariant _IsoGaugePainter old) =>
      old.rmsV != rmsV || old.ab != ab || old.bc != bc || old.cd != cd;
}

/// ============================================================================
/// 2. BIỂU ĐỒ PHỔ FFT 3 TRỤC (X, Y, Z) KÈM VẠCH 1X / 2X
/// ============================================================================
class FftSpectrumCard extends StatelessWidget {
  final MotorFrame frame;
  final bool velocityMode;
  final ValueChanged<bool> onModeChanged;

  const FftSpectrumCard({
    super.key,
    required this.frame,
    required this.velocityMode,
    required this.onModeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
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
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Phổ rung FFT 3 trục (0–200 Hz)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: true, label: Text('Vận tốc (mm/s)')),
                    ButtonSegment(value: false, label: Text('Gia tốc (m/s²)')),
                  ],
                  selected: {velocityMode},
                  onSelectionChanged: (s) => onModeChanged(s.first),
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                const _LegendDot(color: Color(0xFFEF4444), label: 'Trục X'),
                const _LegendDot(color: Color(0xFF22C55E), label: 'Trục Y'),
                const _LegendDot(color: Color(0xFF3B82F6), label: 'Trục Z'),
                if (frame.f1x > 2.0)
                  _LegendDot(
                    color: const Color(0xFFF59E0B),
                    label: '1X (${frame.f1x.toStringAsFixed(1)} Hz)',
                  ),
                if (frame.f1x > 2.0)
                  _LegendDot(
                    color: const Color(0xFFA855F7),
                    label: '2X (${(frame.f1x * 2).toStringAsFixed(1)} Hz)',
                  ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 220,
              width: double.infinity,
              child: CustomPaint(
                painter: _FftPainter(
                  frame: frame,
                  velocityMode: velocityMode,
                  gridColor: cs.outlineVariant.withValues(alpha: 0.45),
                  labelColor: cs.onSurfaceVariant,
                ),
              ),
            ),
            if (frame.peaks.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (int i = 0; i < frame.peaks.length; i++)
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        'Đỉnh ${i + 1}: ${frame.peaks[i].freqHz.toStringAsFixed(1)} Hz — '
                        '${frame.peaks[i].velMms.toStringAsFixed(2)} mm/s '
                        '(${frame.peaks[i].accMs2.toStringAsFixed(2)} m/s²)',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FftPainter extends CustomPainter {
  final MotorFrame frame;
  final bool velocityMode;
  final Color gridColor;
  final Color labelColor;

  _FftPainter({
    required this.frame,
    required this.velocityMode,
    required this.gridColor,
    required this.labelColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const padL = 42.0;
    const padR = 12.0;
    const padT = 14.0;
    const padB = 26.0;
    final plotW = size.width - padL - padR;
    final plotH = size.height - padT - padB;
    if (plotW <= 10 || plotH <= 10) return;

    const maxFreq = 200.0;
    final df = frame.df > 0 ? frame.df : 0.9766;
    final nBins = math.min(
      frame.specX.length,
      (maxFreq / df).ceil() + 1,
    );

    double convert(double acc, double freq) {
      if (!velocityMode) return acc;
      if (freq < 10.0 || freq > 180.0) return 0.0;
      return (acc / (2.0 * math.pi * freq)) * 1000.0;
    }

    double maxY = velocityMode ? 2.0 : 0.5;
    for (int k = 1; k < nBins; k++) {
      final f = k * df;
      final vx = convert(frame.specX[k], f);
      final vy = k < frame.specY.length ? convert(frame.specY[k], f) : 0.0;
      final vz = k < frame.specZ.length ? convert(frame.specZ[k], f) : 0.0;
      if (vx > maxY) maxY = vx;
      if (vy > maxY) maxY = vy;
      if (vz > maxY) maxY = vz;
    }
    maxY *= 1.15;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1.0;

    // Lưới ngang + nhãn Y
    for (int i = 0; i <= 4; i++) {
      final y = padT + plotH * (1 - i / 4.0);
      canvas.drawLine(Offset(padL, y), Offset(padL + plotW, y), gridPaint);
      final val = maxY * (i / 4.0);
      final tp = TextPainter(
        text: TextSpan(
          text: val.toStringAsFixed(val < 10 ? 1 : 0),
          style: TextStyle(color: labelColor, fontSize: 10.5),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(padL - tp.width - 6, y - tp.height / 2));
    }

    // Lưới dọc + nhãn tần số (Hz)
    for (int f = 0; f <= 200; f += 25) {
      final x = padL + (f / maxFreq) * plotW;
      canvas.drawLine(Offset(x, padT), Offset(x, padT + plotH), gridPaint);
      final tp = TextPainter(
        text: TextSpan(
          text: '$f',
          style: TextStyle(color: labelColor, fontSize: 10.5),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, padT + plotH + 6));
    }

    // Vạch đánh dấu 1X và 2X
    void drawHarmonic(double freq, Color color, String label) {
      if (freq <= 2.0 || freq > maxFreq) return;
      final x = padL + (freq / maxFreq) * plotW;
      final p = Paint()
        ..color = color.withValues(alpha: 0.8)
        ..strokeWidth = 1.5;
      for (double y = padT; y < padT + plotH; y += 7) {
        canvas.drawLine(
          Offset(x, y),
          Offset(x, math.min(y + 4, padT + plotH)),
          p,
        );
      }
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
              color: color, fontSize: 10.5, fontWeight: FontWeight.w700),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x + 3, padT + 2));
    }

    drawHarmonic(frame.f1x, const Color(0xFFF59E0B), '1X');
    drawHarmonic(frame.f1x * 2, const Color(0xFFA855F7), '2X');

    // Vẽ đường phổ 3 trục X, Y, Z
    void drawSeries(List<double> data, Color color) {
      if (data.length < 2) return;
      final path = Path();
      bool started = false;
      final limit = math.min(data.length, nBins);
      for (int k = 1; k < limit; k++) {
        final f = k * df;
        if (f > maxFreq) break;
        final v = convert(data[k], f);
        final x = padL + (f / maxFreq) * plotW;
        final y = padT + plotH - (v / maxY).clamp(0.0, 1.0) * plotH;
        if (!started) {
          path.moveTo(x, y);
          started = true;
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.7
          ..strokeJoin = StrokeJoin.round,
      );
    }

    drawSeries(frame.specZ, const Color(0xFF3B82F6));
    drawSeries(frame.specY, const Color(0xFF22C55E));
    drawSeries(frame.specX, const Color(0xFFEF4444));
  }

  @override
  bool shouldRepaint(covariant _FftPainter old) =>
      old.frame.frameCount != frame.frameCount ||
      old.velocityMode != velocityMode;
}

/// ============================================================================
/// 3. BIỂU ĐỒ XU HƯỚNG RMSv & NGƯỠNG CẢNH BÁO
/// ============================================================================
class TrendChartCard extends StatelessWidget {
  final List<TrendPoint> trend;
  final double alarmMm;
  final double isoBC;

  const TrendChartCard({
    super.key,
    required this.trend,
    required this.alarmMm,
    required this.isoBC,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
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
                  'Xu hướng vận tốc rung RMSv theo thời gian',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const Spacer(),
                Text(
                  '${trend.length} khung gần nhất',
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 165,
              width: double.infinity,
              child: CustomPaint(
                painter: _TrendPainter(
                  trend: trend,
                  alarmMm: alarmMm,
                  isoBC: isoBC,
                  gridColor: cs.outlineVariant.withValues(alpha: 0.45),
                  labelColor: cs.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  final List<TrendPoint> trend;
  final double alarmMm;
  final double isoBC;
  final Color gridColor;
  final Color labelColor;

  _TrendPainter({
    required this.trend,
    required this.alarmMm,
    required this.isoBC,
    required this.gridColor,
    required this.labelColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const padL = 40.0;
    const padR = 12.0;
    const padT = 10.0;
    const padB = 20.0;
    final plotW = size.width - padL - padR;
    final plotH = size.height - padT - padB;
    if (plotW <= 10 || plotH <= 10) return;

    double maxY = math.max(alarmMm * 1.25, 2.0);
    for (final pt in trend) {
      if (pt.rmsV * 1.15 > maxY) maxY = pt.rmsV * 1.15;
    }

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (int i = 0; i <= 4; i++) {
      final y = padT + plotH * (1 - i / 4.0);
      canvas.drawLine(Offset(padL, y), Offset(padL + plotW, y), gridPaint);
      final v = maxY * (i / 4.0);
      final tp = TextPainter(
        text: TextSpan(
          text: v.toStringAsFixed(1),
          style: TextStyle(color: labelColor, fontSize: 10.5),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(padL - tp.width - 6, y - tp.height / 2));
    }

    // Đường ngưỡng Alarm (đỏ nét đứt)
    final yAlarm = padT + plotH - (alarmMm / maxY).clamp(0.0, 1.0) * plotH;
    final alarmPaint = Paint()
      ..color = const Color(0xFFDC2626).withValues(alpha: 0.85)
      ..strokeWidth = 1.4;
    for (double x = padL; x < padL + plotW; x += 8) {
      canvas.drawLine(
        Offset(x, yAlarm),
        Offset(math.min(x + 4, padL + plotW), yAlarm),
        alarmPaint,
      );
    }

    if (trend.length < 2) return;

    final path = Path();
    final fill = Path();
    for (int i = 0; i < trend.length; i++) {
      final x = padL + (i / (trend.length - 1)) * plotW;
      final y = padT + plotH - (trend[i].rmsV / maxY).clamp(0.0, 1.0) * plotH;
      if (i == 0) {
        path.moveTo(x, y);
        fill.moveTo(x, padT + plotH);
        fill.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fill.lineTo(x, y);
      }
    }
    fill.lineTo(padL + plotW, padT + plotH);
    fill.close();

    canvas.drawPath(
      fill,
      Paint()..color = const Color(0xFF2563EB).withValues(alpha: 0.12),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF2563EB)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  @override
  bool shouldRepaint(covariant _TrendPainter old) =>
      old.trend.length != trend.length ||
      old.alarmMm != alarmMm ||
      (trend.isNotEmpty &&
          old.trend.isNotEmpty &&
          trend.last.time != old.trend.last.time);
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
