import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_context_extension.dart';
import '../../application/homography_solver.dart';
import '../../application/scanner_controller.dart';
import '../../domain/scanner_models.dart';
import '../widgets/interactive_image_canvas.dart';

/// Step 2: mark the 4 corners of the A4 reference sheet with a magnifying loupe
/// and run local perspective rectification.
class CalibrationStep extends ConsumerWidget {
  const CalibrationStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(scannerControllerProvider);
    final controller = ref.read(scannerControllerProvider.notifier);
    final image = state.originalImage;

    if (image == null || state.corners.length != 4) {
      return const Center(child: Text('Brak wgranego zdjęcia.'));
    }

    final isValidQuad = QuadGeometry.isValidConvexQuad(state.corners);
    final handles = [
      for (var i = 0; i < state.corners.length; i++)
        CanvasHandle<int>(id: i, imagePosition: state.corners[i]),
    ];

    return Stack(
      children: [
        Column(
          children: [
            Container(
              width: double.infinity,
              color: context.colors.surface,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Zaznacz 4 rogi kartki A4 (wzorca skali). Przybliżaj dwoma palcami.',
                    style: context.typo.small.copyWith(
                      color: context.colors.ink,
                    ),
                  ),
                  const Gap(8),
                  Row(
                    children: [
                      for (final orient in A4Orientation.values) ...[
                        Expanded(
                          child: _OrientationChip(
                            label: orient == A4Orientation.portrait
                                ? 'A4 Pionowo (21×29,7)'
                                : 'A4 Poziomo (29,7×21)',
                            selected: state.orientation == orient,
                            onTap: () => controller.setOrientation(orient),
                          ),
                        ),
                        if (orient == A4Orientation.portrait) const Gap(8),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: InteractiveImageCanvas<int>(
                image: image,
                handles: handles,
                onHandleMoved: controller.updateCorner,
                overlayPainterBuilder: (mapper, draggedCorner) =>
                    _CalibrationQuadPainter(
                      corners: state.corners,
                      mapper: mapper,
                      isValidQuad: isValidQuad,
                      draggedIndex: draggedCorner,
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
                  children: [
                    if (!isValidQuad) ...[
                      Container(
                        width: double.infinity,
                        color: context.colors.badBg,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Text(
                          'Krawędzie zaznaczenia nie mogą się przecinać — ustaw 4 rogi kartki w kolejności.',
                          style: context.typo.small.copyWith(
                            color: context.colors.bad,
                          ),
                        ),
                      ),
                      const Gap(10),
                    ] else if (state.errorMessage != null) ...[
                      Container(
                        width: double.infinity,
                        color: context.colors.badBg,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Text(
                          state.errorMessage!,
                          style: context.typo.small.copyWith(
                            color: context.colors.bad,
                          ),
                        ),
                      ),
                      const Gap(10),
                    ],
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: (isValidQuad && !state.isRectifying)
                            ? controller.rectifyAndContinue
                            : null,
                        child: Text(
                          'Wyprostuj i przejdź dalej',
                          style: context.typo.label,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (state.isRectifying)
          Positioned.fill(
            child: ColoredBox(
              color: const Color(0xB3111111),
              child: Center(
                child: Container(
                  color: context.colors.surface,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 24,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: context.colors.ink),
                      const Gap(16),
                      Text(
                        'Prostuję perspektywę...',
                        style: context.typo.heading.copyWith(
                          color: context.colors.ink,
                        ),
                      ),
                      const Gap(4),
                      Text(
                        'Obliczenia wykonywane lokalnie na urządzeniu',
                        style: context.typo.small.copyWith(
                          color: context.colors.ink2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _OrientationChip extends StatelessWidget {
  const _OrientationChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? context.colors.ink : context.colors.sunken,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.typo.small.copyWith(
            color: selected ? context.colors.inkInverse : context.colors.ink,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}

class _CalibrationQuadPainter extends CustomPainter {
  const _CalibrationQuadPainter({
    required this.corners,
    required this.mapper,
    required this.isValidQuad,
    required this.draggedIndex,
  });

  final List<Offset> corners;
  final ImageViewportMapper mapper;
  final bool isValidQuad;
  final int? draggedIndex;

  @override
  void paint(Canvas canvas, Size size) {
    if (corners.length != 4) return;
    final pts = [for (final c in corners) mapper.imageToViewport(c)];

    final accentColor = isValidQuad
        ? AppColors.light.noteYellow
        : AppColors.light.bad;

    final quadPath = Path()
      ..moveTo(pts[0].dx, pts[0].dy)
      ..lineTo(pts[1].dx, pts[1].dy)
      ..lineTo(pts[2].dx, pts[2].dy)
      ..lineTo(pts[3].dx, pts[3].dy)
      ..close();

    canvas.drawPath(
      quadPath,
      Paint()
        ..color = accentColor.withValues(alpha: 0.18)
        ..style = PaintingStyle.fill,
    );

    // High-contrast double stroke so edges stay clear on white A4 paper.
    canvas.drawPath(
      quadPath,
      Paint()
        ..color = const Color(0xCC111111)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      quadPath,
      Paint()
        ..color = accentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round,
    );

    // Draggable corner handles with translucent center so the exact paper corner shows through.
    for (var i = 0; i < pts.length; i++) {
      final p = pts[i];
      final isDragged = i == draggedIndex;
      final radius = isDragged ? 18.0 : 14.0;

      canvas.drawCircle(
        p,
        radius,
        Paint()..color = accentColor.withValues(alpha: isDragged ? 0.35 : 0.22),
      );
      canvas.drawCircle(
        p,
        radius,
        Paint()
          ..color = AppColors.light.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2,
      );
      canvas.drawCircle(
        p,
        radius - 2.0,
        Paint()
          ..color = accentColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
      canvas.drawCircle(p, 2.5, Paint()..color = AppColors.light.ink);
    }
  }

  @override
  bool shouldRepaint(_CalibrationQuadPainter oldDelegate) => true;
}
