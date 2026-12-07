import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_context_extension.dart';
import '../../application/scanner_controller.dart';
import '../../application/scanner_image_exporter.dart';
import '../../domain/scanner_models.dart';
import '../widgets/interactive_image_canvas.dart';

typedef _LineHandleId = ({String lineId, bool isStart});

/// Step 3: add and adjust anonymous measurement rulers on the rectified photo
/// with live centimeter readout and magnifying loupe.
class MeasureStep extends ConsumerWidget {
  const MeasureStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(scannerControllerProvider);
    final controller = ref.read(scannerControllerProvider.notifier);
    final rectified = state.rectified;

    if (rectified == null) {
      return const Center(child: Text('Brak wyprostowanego zdjęcia.'));
    }

    final handles = <CanvasHandle<_LineHandleId>>[
      for (final line in state.lines) ...[
        CanvasHandle<_LineHandleId>(
          id: (lineId: line.id, isStart: true),
          imagePosition: line.start,
        ),
        CanvasHandle<_LineHandleId>(
          id: (lineId: line.id, isStart: false),
          imagePosition: line.end,
        ),
      ],
    ];

    return Column(
      children: [
        Expanded(
          child: InteractiveImageCanvas<_LineHandleId>(
            image: rectified.image,
            handles: handles,
            onHandleMoved: (handleId, newImagePos) =>
                controller.updateLineEndpoint(
                  lineId: handleId.lineId,
                  isStart: handleId.isStart,
                  imagePosition: newImagePos,
                ),
            onTapImage: (tapPos) => _selectNearestLine(
              tapPos: tapPos,
              lines: state.lines,
              pxPerCm: rectified.pxPerCm,
              onSelect: controller.selectLine,
            ),
            overlayPainterBuilder: (mapper, dragged) => _MeasurementLinesPainter(
              lines: state.lines,
              pxPerCm: rectified.pxPerCm,
              activeLineId: dragged?.lineId ?? state.activeLineId,
              draggedHandle: dragged,
              mapper: mapper,
            ),
          ),
        ),
        Container(
          color: context.colors.surface,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (state.lines.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Dodaj pierwszą miarkę. Wskazówka: sprawdź kalibrację mierząc krawędź kartki A4 (21,0 × 29,7 cm).',
                      style: context.typo.small.copyWith(
                        color: context.colors.ink2,
                      ),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: state.lines.length,
                        separatorBuilder: (_, _) => const Gap(8),
                        itemBuilder: (context, index) {
                          final line = state.lines[index];
                          final selected = line.id == state.activeLineId;
                          final label = formatMeasurementCm(
                            line.lengthCm(rectified.pxPerCm),
                          );
                          return GestureDetector(
                            onTap: () => controller.selectLine(line.id),
                            child: Container(
                              padding: const EdgeInsets.only(left: 10, right: 4),
                              decoration: BoxDecoration(
                                color: selected
                                    ? context.colors.noteYellow
                                    : context.colors.sunken,
                                border: Border.all(
                                  color: selected
                                      ? context.colors.ink
                                      : Colors.transparent,
                                  width: 1.5,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '#${index + 1} · $label',
                                    style: context.typo.code.copyWith(
                                      color: context.colors.ink,
                                    ),
                                  ),
                                  const Gap(4),
                                  GestureDetector(
                                    onTap: () => controller.removeLine(line.id),
                                    child: Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: Icon(
                                        Icons.close,
                                        size: 16,
                                        color: context.colors.ink,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                if (state.errorMessage != null) ...[
                  Container(
                    width: double.infinity,
                    color: context.colors.badBg,
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      state.errorMessage!,
                      style: context.typo.small.copyWith(
                        color: context.colors.bad,
                      ),
                    ),
                  ),
                ],
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 50,
                        child: OutlinedButton.icon(
                          onPressed: state.isExporting
                              ? null
                              : () => controller.addMeasurementLine(),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: context.colors.noteYellow,
                            foregroundColor: context.colors.ink,
                            side: BorderSide(
                              color: context.colors.ink,
                              width: 1.5,
                            ),
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.zero,
                            ),
                          ),
                          icon: const Icon(Icons.straighten),
                          label: Text(
                            'Dodaj miarkę',
                            style: context.typo.label,
                          ),
                        ),
                      ),
                    ),
                    const Gap(12),
                    Expanded(
                      child: SizedBox(
                        height: 50,
                        child: ElevatedButton(
                          onPressed:
                              (state.lines.isNotEmpty && !state.isExporting)
                              ? controller.renderExportAndContinue
                              : null,
                          child: state.isExporting
                              ? SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: context.colors.inkInverse,
                                  ),
                                )
                              : Text(
                                  'Zapisz i podgląd',
                                  style: context.typo.label,
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _selectNearestLine({
    required Offset tapPos,
    required List<MeasurementLine> lines,
    required double pxPerCm,
    required void Function(String?) onSelect,
  }) {
    final hitThresholdPx = math.max(24.0, pxPerCm * 2.5);
    String? closestId;
    var bestDist = hitThresholdPx;

    for (final line in lines) {
      final d = _pointToSegmentDistance(tapPos, line.start, line.end);
      if (d < bestDist) {
        bestDist = d;
        closestId = line.id;
      }
    }
    onSelect(closestId);
  }

  double _pointToSegmentDistance(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final lenSq = ab.dx * ab.dx + ab.dy * ab.dy;
    if (lenSq < 1e-6) return (p - a).distance;
    final t = (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / lenSq).clamp(
      0.0,
      1.0,
    );
    final proj = Offset(a.dx + t * ab.dx, a.dy + t * ab.dy);
    return (p - proj).distance;
  }
}

class _MeasurementLinesPainter extends CustomPainter {
  const _MeasurementLinesPainter({
    required this.lines,
    required this.pxPerCm,
    required this.activeLineId,
    required this.draggedHandle,
    required this.mapper,
  });

  final List<MeasurementLine> lines;
  final double pxPerCm;
  final String? activeLineId;
  final _LineHandleId? draggedHandle;
  final ImageViewportMapper mapper;

  @override
  void paint(Canvas canvas, Size size) {
    // Paint inactive lines first, active line on top so it never gets occluded.
    for (final line in lines) {
      if (line.id != activeLineId) {
        _paintLine(canvas, size, line, isActive: false);
      }
    }
    for (final line in lines) {
      if (line.id == activeLineId) {
        _paintLine(canvas, size, line, isActive: true);
      }
    }
  }

  void _paintLine(
    Canvas canvas,
    Size viewportSize,
    MeasurementLine line, {
    required bool isActive,
  }) {
    final start = mapper.imageToViewport(line.start);
    final end = mapper.imageToViewport(line.end);
    final delta = end - start;
    final length = delta.distance;

    final outlinePaint = Paint()
      ..color = const Color(0xD9111111)
      ..strokeWidth = isActive ? 5.2 : 4.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final innerPaint = Paint()
      ..color = isActive ? AppColors.light.noteYellow : const Color(0xFFFFFFFF)
      ..strokeWidth = isActive ? 2.6 : 2.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawLine(start, end, outlinePaint);
    canvas.drawLine(start, end, innerPaint);

    // Perpendicular end-caps.
    if (length > 1) {
      final perp = Offset(-delta.dy / length, delta.dx / length);
      const capHalf = 9.0;
      for (final p in [start, end]) {
        canvas.drawLine(p + perp * capHalf, p - perp * capHalf, outlinePaint);
        canvas.drawLine(p + perp * capHalf, p - perp * capHalf, innerPaint);
      }
    }

    // Draggable endpoints.
    for (final (isStart, p) in [(true, start), (false, end)]) {
      final isDragged =
          draggedHandle?.lineId == line.id && draggedHandle?.isStart == isStart;
      final r = isDragged ? 15.0 : (isActive ? 11.5 : 9.0);

      canvas.drawCircle(
        p,
        r,
        Paint()
          ..color =
              (isActive ? AppColors.light.noteYellow : const Color(0xFFFFFFFF))
                  .withValues(alpha: isDragged ? 0.45 : 0.28),
      );
      canvas.drawCircle(
        p,
        r,
        Paint()
          ..color = AppColors.light.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6,
      );
      canvas.drawCircle(
        p,
        r - 1.8,
        Paint()
          ..color = isActive
              ? AppColors.light.noteYellow
              : const Color(0xFFFFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
      canvas.drawCircle(p, 2.2, Paint()..color = AppColors.light.ink);
    }

    // Minimalist FitCheck dimension pill at midpoint.
    final label = formatMeasurementCm(line.lengthCm(pxPerCm));
    final textPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontFamily: 'Rubik',
          fontWeight: FontWeight.w700,
          fontSize: isActive ? 14 : 13,
          color: AppColors.light.ink,
          height: 1.1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    const padH = 8.0;
    const padV = 4.0;
    final boxW = textPainter.width + padH * 2;
    final boxH = textPainter.height + padV * 2;

    final mid = Offset((start.dx + end.dx) / 2, (start.dy + end.dy) / 2);
    final left = (mid.dx - boxW / 2)
        .clamp(6.0, math.max(6.0, viewportSize.width - boxW - 6.0))
        .toDouble();
    final top = (mid.dy - boxH / 2)
        .clamp(6.0, math.max(6.0, viewportSize.height - boxH - 6.0))
        .toDouble();
    final rect = Rect.fromLTWH(left, top, boxW, boxH);

    canvas.drawRect(
      rect.shift(const Offset(2, 2)),
      Paint()..color = const Color(0x55111111),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..color = isActive
            ? AppColors.light.noteYellow
            : const Color(0xF2FFFFFF),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..color = AppColors.light.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = isActive ? 1.8 : 1.2,
    );

    textPainter.paint(canvas, Offset(left + padH, top + padV));
  }

  @override
  bool shouldRepaint(_MeasurementLinesPainter oldDelegate) => true;
}
