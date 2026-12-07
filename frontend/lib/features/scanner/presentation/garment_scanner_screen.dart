import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/theme_context_extension.dart';
import '../application/scanner_controller.dart';
import '../domain/scanner_models.dart';
import 'steps/calibration_step.dart';
import 'steps/export_step.dart';
import 'steps/measure_step.dart';
import 'steps/photo_pick_step.dart';

/// Full-screen 4-step garment scanner prototype:
/// Photo → A4 Calibration & Perspective Rectification → Measurements → Export.
class GarmentScannerScreen extends ConsumerWidget {
  const GarmentScannerScreen({super.key});

  void _handleBack(BuildContext context, WidgetRef ref, ScannerState state) {
    final controller = ref.read(scannerControllerProvider.notifier);
    switch (state.step) {
      case ScannerStep.photo:
        context.pop();
      case ScannerStep.calibrate:
        controller.goToStep(ScannerStep.photo);
      case ScannerStep.measure:
        controller.goToStep(ScannerStep.calibrate);
      case ScannerStep.export:
        controller.goToStep(ScannerStep.measure);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(scannerControllerProvider);
    final controller = ref.read(scannerControllerProvider.notifier);
    final isBusy =
        state.isLoadingPhoto || state.isRectifying || state.isExporting;

    return PopScope(
      canPop: state.step == ScannerStep.photo && !isBusy,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || isBusy) return;
        _handleBack(context, ref, state);
      },
      child: Scaffold(
        backgroundColor: context.colors.ground,
        appBar: AppBar(
          leading: IconButton(
            onPressed: isBusy ? null : () => _handleBack(context, ref, state),
            icon: Icon(Icons.arrow_back, color: context.colors.ink),
            tooltip: 'Wstecz',
          ),
          title: Text(
            'Skaner ubrań',
            style: context.typo.heading.copyWith(color: context.colors.ink),
          ),
          actions: [
            IconButton(
              onPressed: isBusy ? null : () => context.pop(),
              icon: Icon(Icons.close, color: context.colors.ink),
              tooltip: 'Zamknij skaner',
            ),
          ],
        ),
        body: Column(
          children: [
            _ScannerStepBar(
              currentStep: state.step,
              unlockedSteps: {
                ScannerStep.photo,
                if (state.originalImage != null) ScannerStep.calibrate,
                if (state.rectified != null) ScannerStep.measure,
                if (state.exportedPng != null) ScannerStep.export,
              },
              onSelectStep: isBusy ? null : controller.goToStep,
            ),
            Expanded(
              child: switch (state.step) {
                ScannerStep.photo => const PhotoPickStep(),
                ScannerStep.calibrate => const CalibrationStep(),
                ScannerStep.measure => const MeasureStep(),
                ScannerStep.export => const ExportStep(),
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ScannerStepBar extends StatelessWidget {
  const _ScannerStepBar({
    required this.currentStep,
    required this.unlockedSteps,
    required this.onSelectStep,
  });

  final ScannerStep currentStep;
  final Set<ScannerStep> unlockedSteps;
  final ValueChanged<ScannerStep>? onSelectStep;

  @override
  Widget build(BuildContext context) {
    const steps = ScannerStep.values;

    return Container(
      color: context.colors.surface,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          for (var i = 0; i < steps.length; i++) ...[
            Expanded(
              child: _StepPill(
                index: i + 1,
                step: steps[i],
                isCurrent: steps[i] == currentStep,
                isUnlocked: unlockedSteps.contains(steps[i]),
                onTap:
                    (unlockedSteps.contains(steps[i]) && onSelectStep != null)
                    ? () => onSelectStep!(steps[i])
                    : null,
              ),
            ),
            if (i < steps.length - 1) const SizedBox(width: 4),
          ],
        ],
      ),
    );
  }
}

class _StepPill extends StatelessWidget {
  const _StepPill({
    required this.index,
    required this.step,
    required this.isCurrent,
    required this.isUnlocked,
    required this.onTap,
  });

  final int index;
  final ScannerStep step;
  final bool isCurrent;
  final bool isUnlocked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bgColor = isCurrent
        ? context.colors.noteYellow
        : (isUnlocked ? context.colors.sunken : Colors.transparent);
    final fgColor = (isCurrent || isUnlocked)
        ? context.colors.ink
        : context.colors.ink2.withValues(alpha: 0.55);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        decoration: BoxDecoration(
          color: bgColor,
          border: Border(
            bottom: BorderSide(
              color: isCurrent ? context.colors.ink : context.colors.sunken,
              width: 2,
            ),
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          '$index. ${step.label}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.typo.small.copyWith(
            color: fgColor,
            fontSize: 12,
            fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
