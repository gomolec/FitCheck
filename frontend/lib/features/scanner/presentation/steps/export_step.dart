import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/theme/theme_context_extension.dart';
import '../../application/scanner_controller.dart';
import '../../application/scanner_image_exporter.dart';
import '../../domain/scanner_models.dart';

/// Step 4: preview the final photo with baked minimalist measurement overlays
/// and export it to the device gallery or share sheet.
class ExportStep extends ConsumerStatefulWidget {
  const ExportStep({super.key});

  @override
  ConsumerState<ExportStep> createState() => _ExportStepState();
}

class _ExportStepState extends ConsumerState<ExportStep> {
  bool _savingGallery = false;
  bool _sharing = false;
  String? _statusMessage;
  bool _statusIsError = false;

  Future<void> _saveToGallery() async {
    final pngBytes = ref.read(scannerControllerProvider).exportedPng;
    if (pngBytes == null) return;

    setState(() {
      _savingGallery = true;
      _statusMessage = null;
      _statusIsError = false;
    });

    try {
      final name = 'fitcheck_scan_${DateTime.now().millisecondsSinceEpoch}';
      await Gal.putImageBytes(pngBytes, name: name);
      if (!mounted) return;
      setState(() {
        _savingGallery = false;
        _statusMessage = 'Zdjęcie z miarkami zostało zapisane w galerii.';
        _statusIsError = false;
      });
    } on GalException catch (e) {
      if (!mounted) return;
      setState(() {
        _savingGallery = false;
        _statusMessage = e.type == GalExceptionType.permissionDenied
            ? 'Brak uprawnień do zapisu w galerii. Nadaj dostęp w ustawieniach telefonu.'
            : 'Nie udało się zapisać zdjęcia w galerii (${e.type.message}).';
        _statusIsError = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _savingGallery = false;
        _statusMessage = 'Wystąpił błąd zapisu zdjęcia: $e';
        _statusIsError = true;
      });
    }
  }

  Future<void> _sharePhoto() async {
    final pngBytes = ref.read(scannerControllerProvider).exportedPng;
    if (pngBytes == null) return;

    setState(() {
      _sharing = true;
      _statusMessage = null;
      _statusIsError = false;
    });

    try {
      final tempDir = await getTemporaryDirectory();
      final fileName =
          'fitcheck_scan_${DateTime.now().millisecondsSinceEpoch}.png';
      final file = File('${tempDir.path}/$fileName');
      await file.writeAsBytes(pngBytes, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: 'Zdjęcie z wymiarami — FitCheck',
        ),
      );
      if (!mounted) return;
      setState(() => _sharing = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sharing = false;
        _statusMessage = 'Nie udało się udostępnić zdjęcia: $e';
        _statusIsError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(scannerControllerProvider);
    final pngBytes = state.exportedPng;
    final rectified = state.rectified;

    if (pngBytes == null || rectified == null) {
      return const Center(child: Text('Brak wyrenderowanego zdjęcia.'));
    }

    final summary = [
      for (var i = 0; i < state.lines.length; i++)
        '#${i + 1}: ${formatMeasurementCm(state.lines[i].lengthCm(rectified.pxPerCm))}',
    ].join('  •  ');

    return Column(
      children: [
        Expanded(
          child: Container(
            width: double.infinity,
            color: context.colors.sunken,
            child: InteractiveViewer(
              minScale: 1.0,
              maxScale: 4.0,
              child: Center(
                child: Image.memory(
                  pngBytes,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                ),
              ),
            ),
          ),
        ),
        Container(
          width: double.infinity,
          color: context.colors.surface,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Zmierzone odcinki (na płasko)',
                  style: context.typo.small.copyWith(
                    color: context.colors.ink2,
                  ),
                ),
                const Gap(4),
                Text(
                  summary.isEmpty ? 'Brak miarek' : summary,
                  style: context.typo.code.copyWith(color: context.colors.ink),
                ),
                if (_statusMessage != null) ...[
                  const Gap(12),
                  Container(
                    width: double.infinity,
                    color: _statusIsError
                        ? context.colors.badBg
                        : context.colors.okBg,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Text(
                      _statusMessage!,
                      style: context.typo.small.copyWith(
                        color: _statusIsError
                            ? context.colors.bad
                            : context.colors.ok,
                      ),
                    ),
                  ),
                ],
                const Gap(14),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _savingGallery ? null : _saveToGallery,
                    icon: _savingGallery
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: context.colors.inkInverse,
                            ),
                          )
                        : const Icon(Icons.download_outlined),
                    label: Text(
                      _savingGallery ? 'Zapisywanie...' : 'Zapisz w galerii',
                      style: context.typo.label,
                    ),
                  ),
                ),
                const Gap(10),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed: _sharing ? null : _sharePhoto,
                          style: OutlinedButton.styleFrom(
                            backgroundColor: context.colors.surface,
                            foregroundColor: context.colors.ink,
                            side: BorderSide(
                              color: context.colors.ink,
                              width: 1.5,
                            ),
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.zero,
                            ),
                          ),
                          icon: const Icon(Icons.share_outlined, size: 18),
                          label: Text(
                            _sharing ? 'Otwieranie...' : 'Udostępnij',
                            style: context.typo.label,
                          ),
                        ),
                      ),
                    ),
                    const Gap(10),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: TextButton.icon(
                          onPressed: () => ref
                              .read(scannerControllerProvider.notifier)
                              .goToStep(ScannerStep.measure),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: Text(
                            'Popraw miarki',
                            style: context.typo.label.copyWith(
                              color: context.colors.ink,
                            ),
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
}
