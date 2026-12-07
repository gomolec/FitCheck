import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/theme_context_extension.dart';
import '../../application/scanner_controller.dart';
import '../../domain/scanner_models.dart';

/// Step 1: pick a garment photo from gallery or invoke the system camera.
class PhotoPickStep extends ConsumerStatefulWidget {
  const PhotoPickStep({super.key});

  @override
  ConsumerState<PhotoPickStep> createState() => _PhotoPickStepState();
}

class _PhotoPickStepState extends ConsumerState<PhotoPickStep> {
  final ImagePicker _picker = ImagePicker();
  String? _pickerError;

  Future<void> _pick(ImageSource source) async {
    setState(() => _pickerError = null);
    try {
      final file = await _picker.pickImage(source: source);
      if (file == null || !mounted) return;

      final bytes = await file.readAsBytes();
      if (!mounted) return;
      await ref.read(scannerControllerProvider.notifier).loadPhotoBytes(bytes);
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _pickerError = source == ImageSource.camera
            ? 'Nie udało się otworzyć aparatu. Sprawdź uprawnienia aplikacji.'
            : 'Nie udało się pobrać zdjęcia z galerii. Sprawdź uprawnienia aplikacji.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(scannerControllerProvider);
    final error = _pickerError ?? state.errorMessage;
    final busy = state.isLoadingPhoto;

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Gap(12),
          _buildHeroBanner(context),
          const Gap(24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Jak przygotować zdjęcie?',
                  style: context.typo.heading.copyWith(
                    color: context.colors.ink,
                  ),
                ),
                const Gap(12),
                Container(
                  width: double.infinity,
                  color: context.colors.surface,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: const [
                      _TipRow(
                        icon: Icons.description_outlined,
                        text:
                            'Połóż wzorzec skali (kartkę A4) płasko obok ubrania — wszystkie 4 rogi muszą być widoczne.',
                      ),
                      Gap(12),
                      _TipRow(
                        icon: Icons.crop_free,
                        text:
                            'Zostaw wyraźny odstęp wokół ubrania i kartki, aby po wyprostowaniu nie uciąć krawędzi.',
                      ),
                      Gap(12),
                      _TipRow(
                        icon: Icons.camera_outlined,
                        text:
                            'Użyj głównego obiektywu 1× (bez 0,5×) i zrób zdjęcie możliwie prostopadle z góry.',
                      ),
                    ],
                  ),
                ),
                if (error != null) ...[
                  const Gap(16),
                  Container(
                    width: double.infinity,
                    color: context.colors.badBg,
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      error,
                      style: context.typo.small.copyWith(
                        color: context.colors.bad,
                      ),
                    ),
                  ),
                ],
                const Gap(24),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton.icon(
                    onPressed: busy ? null : () => _pick(ImageSource.gallery),
                    icon: busy
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: context.colors.inkInverse,
                            ),
                          )
                        : const Icon(Icons.photo_library_outlined),
                    label: Text(
                      busy ? 'Wczytywanie zdjęcia...' : 'Wybierz z galerii',
                      style: context.typo.label,
                    ),
                  ),
                ),
                const Gap(12),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : () => _pick(ImageSource.camera),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: context.colors.surface,
                      foregroundColor: context.colors.ink,
                      side: BorderSide(color: context.colors.ink, width: 1.5),
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.zero,
                      ),
                    ),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: Text(
                      'Zrób zdjęcie aparatem',
                      style: context.typo.label,
                    ),
                  ),
                ),
                if (state.originalImage != null) ...[
                  const Gap(16),
                  Center(
                    child: TextButton.icon(
                      onPressed: busy
                          ? null
                          : () => ref
                                .read(scannerControllerProvider.notifier)
                                .goToStep(ScannerStep.calibrate),
                      icon: const Icon(Icons.arrow_forward),
                      label: Text(
                        'Wróć do wgranego zdjęcia',
                        style: context.typo.label.copyWith(
                          color: context.colors.ink,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroBanner(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Transform.rotate(
          angle: -0.015,
          child: Container(
            width: double.infinity,
            color: context.colors.noteYellow,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                'SKANER UBRAŃ',
                style: context.typo.markerL.copyWith(color: context.colors.ink),
              ),
            ),
          ),
        ),
        Positioned(
          top: -10,
          right: 16,
          child: Transform.rotate(
            angle: -0.08,
            child: Container(
              width: 100,
              height: 26,
              color: context.colors.tape,
            ),
          ),
        ),
      ],
    );
  }
}

class _TipRow extends StatelessWidget {
  const _TipRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: context.colors.ink),
        const Gap(12),
        Expanded(
          child: Text(
            text,
            style: context.typo.small.copyWith(color: context.colors.ink2),
          ),
        ),
      ],
    );
  }
}
