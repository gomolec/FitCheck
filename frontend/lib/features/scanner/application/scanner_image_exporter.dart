import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../domain/scanner_models.dart';

/// Formats a centimeter measurement using Polish comma decimal separator (e.g. `52,4 cm`).
String formatMeasurementCm(double cm) {
  final formatted = cm.toStringAsFixed(1).replaceAll('.', ',');
  return '$formatted cm';
}

/// Renders the rectified garment photo with minimalist FitCheck measurement overlays
/// permanently baked onto the bitmap and returns PNG bytes.
Future<Uint8List> exportMeasuredImagePng({
  required RectifiedImageData rectified,
  required List<MeasurementLine> lines,
}) async {
  final width = rectified.width;
  final height = rectified.height;

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(
    recorder,
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
  );

  // 1. Draw the rectified garment photo at native resolution.
  canvas.drawImage(rectified.image, Offset.zero, Paint()..filterQuality = FilterQuality.high);

  // 2. Scale strokes and typography proportionally to image resolution.
  final unit = (math.max(width, height) / 1000.0).clamp(0.7, 2.4);

  for (final line in lines) {
    _drawBakedMeasurementLine(
      canvas: canvas,
      line: line,
      pxPerCm: rectified.pxPerCm,
      unit: unit,
      imageSize: Size(width.toDouble(), height.toDouble()),
    );
  }

  final picture = recorder.endRecording();
  final rendered = await picture.toImage(width, height);
  try {
    final byteData = await rendered.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw StateError('Nie udało się wygenerować pliku PNG.');
    }
    return byteData.buffer.asUint8List();
  } finally {
    rendered.dispose();
    picture.dispose();
  }
}

void _drawBakedMeasurementLine({
  required Canvas canvas,
  required MeasurementLine line,
  required double pxPerCm,
  required double unit,
  required Size imageSize,
}) {
  final start = line.start;
  final end = line.end;
  final delta = end - start;
  final length = delta.distance;
  if (length < 1) return;

  final dir = Offset(delta.dx / length, delta.dy / length);
  final perp = Offset(-dir.dy, dir.dx);
  final capHalf = 13.0 * unit;

  final outlinePaint = Paint()
    ..color = const Color(0xD9111111)
    ..strokeWidth = 6.0 * unit
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;

  final innerPaint = Paint()
    ..color = const Color(0xFFFFFFFF)
    ..strokeWidth = 2.8 * unit
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;

  // Main ruler shaft.
  canvas.drawLine(start, end, outlinePaint);
  canvas.drawLine(start, end, innerPaint);

  // Perpendicular end-caps (T-ticks) at both endpoints.
  for (final point in [start, end]) {
    final capA = point + perp * capHalf;
    final capB = point - perp * capHalf;
    canvas.drawLine(capA, capB, outlinePaint);
    canvas.drawLine(capA, capB, innerPaint);
  }

  // Endpoint anchors.
  final dotOutline = Paint()..color = AppColors.light.ink;
  final dotFill = Paint()..color = AppColors.light.noteYellow;
  for (final point in [start, end]) {
    canvas.drawCircle(point, 5.5 * unit, dotOutline);
    canvas.drawCircle(point, 3.2 * unit, dotFill);
  }

  // Minimalist FitCheck dimension pill centered on the line.
  final labelText = formatMeasurementCm(line.lengthCm(pxPerCm));
  final textPainter = TextPainter(
    text: TextSpan(
      text: labelText,
      style: TextStyle(
        fontFamily: 'Rubik',
        fontWeight: FontWeight.w700,
        fontSize: 22.0 * unit,
        color: AppColors.light.ink,
        height: 1.1,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  final padH = 12.0 * unit;
  final padV = 6.0 * unit;
  final boxW = textPainter.width + padH * 2;
  final boxH = textPainter.height + padV * 2;

  final mid = line.midpoint;
  final margin = 8.0 * unit;
  final left = (mid.dx - boxW / 2)
      .clamp(margin, math.max(margin, imageSize.width - boxW - margin))
      .toDouble();
  final top = (mid.dy - boxH / 2)
      .clamp(margin, math.max(margin, imageSize.height - boxH - margin))
      .toDouble();
  final pillRect = Rect.fromLTWH(left, top, boxW, boxH);

  // Subtle hard offset shadow matching FitCheck analog aesthetic.
  canvas.drawRect(
    pillRect.shift(Offset(2.5 * unit, 2.5 * unit)),
    Paint()..color = const Color(0x66111111),
  );

  // Flat yellow tag + crisp dark border.
  canvas.drawRect(pillRect, Paint()..color = AppColors.light.noteYellow);
  canvas.drawRect(
    pillRect,
    Paint()
      ..color = AppColors.light.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * unit,
  );

  textPainter.paint(canvas, Offset(left + padH, top + padV));
}
