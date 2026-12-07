import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';

/// Circular magnifying glass showing a zoomed crop of [image] centered at
/// [targetImagePos], with a precision open-center crosshair.
class MagnifierLoupe extends StatelessWidget {
  const MagnifierLoupe({
    super.key,
    required this.image,
    required this.targetImagePos,
    required this.touchViewportPos,
    required this.viewportSize,
    required this.currentImageToViewportScale,
    this.diameter = 116,
  });

  final ui.Image image;
  final Offset targetImagePos;
  final Offset touchViewportPos;
  final Size viewportSize;
  final double currentImageToViewportScale;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    final radius = diameter / 2;
    const edgeMargin = 12.0;

    // Default: float directly above the user's finger.
    var left = touchViewportPos.dx - radius;
    var top = touchViewportPos.dy - diameter - 44;

    // If too close to the top edge, shift to the opposite horizontal side of the finger.
    if (top < edgeMargin) {
      top = (touchViewportPos.dy - radius).clamp(
        edgeMargin,
        math.max(edgeMargin, viewportSize.height - diameter - edgeMargin),
      );
      final onLeftHalf = touchViewportPos.dx < viewportSize.width / 2;
      left = onLeftHalf
          ? touchViewportPos.dx + 48
          : touchViewportPos.dx - diameter - 48;
    }

    left = left.clamp(
      edgeMargin,
      math.max(edgeMargin, viewportSize.width - diameter - edgeMargin),
    );

    // Zoom ~2.6x relative to current screen scale, with a minimum readable pixel zoom.
    final loupeScale = (currentImageToViewportScale * 2.6).clamp(1.4, 8.0);

    return Positioned(
      left: left,
      top: top,
      width: diameter,
      height: diameter,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Color(0x55000000),
                blurRadius: 14,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: CustomPaint(
            painter: _LoupePainter(
              image: image,
              targetImagePos: targetImagePos,
              loupeScale: loupeScale,
            ),
          ),
        ),
      ),
    );
  }
}

class _LoupePainter extends CustomPainter {
  const _LoupePainter({
    required this.image,
    required this.targetImagePos,
    required this.loupeScale,
  });

  final ui.Image image;
  final Offset targetImagePos;
  final double loupeScale;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final clipPath = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius));

    canvas.save();
    canvas.clipPath(clipPath);

    // Neutral dark backdrop if target approaches image border.
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF1A1A1A),
    );

    // Source crop in image pixel coordinates centered on targetImagePos.
    final srcHalf = radius / loupeScale;
    final srcRect = Rect.fromLTRB(
      targetImagePos.dx - srcHalf,
      targetImagePos.dy - srcHalf,
      targetImagePos.dx + srcHalf,
      targetImagePos.dy + srcHalf,
    );
    final dstRect = Offset.zero & size;

    canvas.drawImageRect(
      image,
      srcRect,
      dstRect,
      Paint()..filterQuality = FilterQuality.medium,
    );

    // Precision crosshair with an open center so the exact target pixel stays visible.
    const gap = 5.0;
    const arm = 18.0;
    final shadowCross = Paint()
      ..color = const Color(0xCC111111)
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;
    final lightCross = Paint()
      ..color = AppColors.light.noteYellow
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    final segments = <(Offset, Offset)>[
      (Offset(center.dx - arm, center.dy), Offset(center.dx - gap, center.dy)),
      (Offset(center.dx + gap, center.dy), Offset(center.dx + arm, center.dy)),
      (Offset(center.dx, center.dy - arm), Offset(center.dx, center.dy - gap)),
      (Offset(center.dx, center.dy + gap), Offset(center.dx, center.dy + arm)),
    ];

    for (final (a, b) in segments) {
      canvas.drawLine(a, b, shadowCross);
      canvas.drawLine(a, b, lightCross);
    }
    canvas.drawCircle(center, 1.5, Paint()..color = AppColors.light.noteYellow);

    canvas.restore();

    // Crisp FitCheck double ring border.
    canvas.drawCircle(
      center,
      radius - 1.5,
      Paint()
        ..color = AppColors.light.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0,
    );
    canvas.drawCircle(
      center,
      radius - 4.0,
      Paint()
        ..color = AppColors.light.noteYellow
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_LoupePainter oldDelegate) =>
      oldDelegate.image != image ||
      oldDelegate.targetImagePos != targetImagePos ||
      oldDelegate.loupeScale != loupeScale;
}
