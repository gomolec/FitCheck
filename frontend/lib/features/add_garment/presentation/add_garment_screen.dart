import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/routing/app_routes.dart';
import '../../../core/theme/theme_context_extension.dart';
import '../data/garment_repository.dart';
import '../domain/garment.dart';
import '../../../core/widgets/form_widgets.dart';

/// Three-step flow: garment › measurements › share code.
class AddGarmentScreen extends ConsumerStatefulWidget {
  const AddGarmentScreen({super.key});

  @override
  ConsumerState<AddGarmentScreen> createState() => _AddGarmentScreenState();
}

class _AddGarmentScreenState extends ConsumerState<AddGarmentScreen> {
  static const _garmentStep = 0;
  static const _measurementsStep = 1;
  static const _codeStep = 2;
  static const _stepLabels = ['Ubranie', 'Wymiary', 'Kod'];

  int _step = _garmentStep;
  GarmentCategory _category = GarmentCategory.tshirt;
  final _sizeLabel = TextEditingController();
  final _measurements = {
    for (final type in MeasurementType.values) type: TextEditingController(),
  };
  Set<MeasurementType> _invalid = {};
  bool _saving = false;
  bool _copied = false;
  String? _error;
  String? _code;
  NewGarment? _saved;

  @override
  void dispose() {
    _sizeLabel.dispose();
    for (final controller in _measurements.values) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Parses filled-in fields (accepts `52.5` and `52,5`) and collects
  /// the ones that are not numbers greater than 0.
  (Map<MeasurementType, double>, Set<MeasurementType>) _parseMeasurements() {
    final values = <MeasurementType, double>{};
    final invalid = <MeasurementType>{};
    for (final MapEntry(key: type, value: controller)
        in _measurements.entries) {
      final text = controller.text.trim().replaceAll(',', '.');
      if (text.isEmpty) continue;
      final value = double.tryParse(text);
      if (value == null || value <= 0) {
        invalid.add(type);
      } else {
        values[type] = value;
      }
    }
    return (values, invalid);
  }

  Future<void> _save() async {
    final (measurements, invalid) = _parseMeasurements();
    if (invalid.isNotEmpty) {
      setState(() {
        _invalid = invalid;
        _error = 'Wymiary muszą być liczbami większymi od 0.';
      });
      return;
    }
    if (measurements.isEmpty) {
      setState(() {
        _invalid = {};
        _error = 'Podaj przynajmniej jeden wymiar.';
      });
      return;
    }

    setState(() {
      _saving = true;
      _invalid = {};
      _error = null;
    });
    final size = _sizeLabel.text.trim();
    final garment = NewGarment(
      category: _category,
      sizeLabel: size.isEmpty ? null : size,
      measurementsCm: measurements,
    );
    final code = await ref.read(garmentRepositoryProvider).save(garment);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saved = garment;
      _code = code;
      _copied = false;
      _step = _codeStep;
    });
  }

  Future<void> _copyCode() async {
    await Clipboard.setData(ClipboardData(text: '#${_code!}'));
    if (!mounted) return;
    setState(() => _copied = true);
  }

  /// Clears the form and starts again from the first step.
  void _restart() {
    _sizeLabel.clear();
    for (final controller in _measurements.values) {
      controller.clear();
    }
    setState(() {
      _step = _garmentStep;
      _category = GarmentCategory.tshirt;
      _invalid = {};
      _error = null;
      _code = null;
      _saved = null;
      _copied = false;
    });
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
      return;
    }
    _restart();
    StatefulNavigationShell.maybeOf(context)?.goBranch(0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.ground,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(context),
            Expanded(
              child: switch (_step) {
                _garmentStep => _buildGarmentStep(context),
                _measurementsStep => _buildMeasurementsStep(context),
                _ => _buildCodeStep(context),
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Tab header like on the other tabs: yellow marker title, then the steps.
  Widget _buildHeader(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 48,
            child: Row(
              children: [
                if (_step == _measurementsStep) ...[
                  _HeaderIconButton(
                    icon: Icons.chevron_left,
                    tooltip: 'Wstecz',
                    onPressed: () => setState(() => _step = _garmentStep),
                  ),
                  const Gap(8),
                ],
                Transform.rotate(
                  angle: -0.04,
                  child: Container(
                    color: colors.noteYellow,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    child: Text(
                      'Dodaj ubranie',
                      style: context.typo.markerM.copyWith(color: colors.ink),
                    ),
                  ),
                ),
                const Spacer(),
                if (_step == _codeStep)
                  _HeaderIconButton(
                    icon: Icons.close,
                    tooltip: 'Zamknij',
                    onPressed: _close,
                  ),
              ],
            ),
          ),
          const Gap(12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: FormSteps(labels: _stepLabels, current: _step),
          ),
        ],
      ),
    );
  }

  /// Scrollable step with a hero note on top and a primary action pinned
  /// to the bottom.
  Widget _stepLayout({
    required String title,
    required String subtitle,
    required List<Widget> children,
    required Widget action,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Gap(16),
                HeroNote(title: title, subtitle: subtitle),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: children,
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: action,
        ),
      ],
    );
  }

  Widget _buildGarmentStep(BuildContext context) {
    final colors = context.colors;
    return _stepLayout(
      title: 'CO DODAJESZ?',
      subtitle: 'kategoria i rozmiar',
      action: FormButton(
        label: 'Dalej',
        onPressed: () => setState(() => _step = _measurementsStep),
      ),
      children: [
        Container(
          color: colors.sunken,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.photo_camera_outlined, size: 24, color: colors.ink),
              const Gap(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Zmierz ze zdjęcia',
                      style: context.typo.label.copyWith(color: colors.ink),
                    ),
                    const Gap(2),
                    Text(
                      'Prototyp skanera: połóż kartkę A4 obok ubrania.',
                      style: context.typo.small.copyWith(color: colors.ink2),
                    ),
                  ],
                ),
              ),
              const Gap(12),
              SizedBox(
                width: 96,
                child: FormButton(
                  label: 'Skanuj',
                  variant: FormButtonVariant.secondary,
                  size: FormButtonSize.medium,
                  onPressed: () => context.push(AppRoutes.scanner),
                ),
              ),
            ],
          ),
        ),
        const Gap(24),
        Text(
          'Kategoria',
          style: context.typo.small.copyWith(color: colors.ink),
        ),
        const Gap(6),
        FormSegmented<GarmentCategory>(
          values: GarmentCategory.values,
          selected: _category,
          labelOf: (category) => category.label,
          onChanged: (category) => setState(() => _category = category),
        ),
        const Gap(16),
        FormInput(
          label: 'Rozmiar z metki (opcjonalnie)',
          controller: _sizeLabel,
          hint: 'np. M',
        ),
      ],
    );
  }

  Widget _buildMeasurementsStep(BuildContext context) {
    final colors = context.colors;
    final types = MeasurementType.values;
    return _stepLayout(
      title: 'WYMIARY',
      subtitle: 'zmierz ubranie na płasko',
      action: FormButton(
        label: _saving ? 'Zapisywanie...' : 'Wygeneruj kod',
        onPressed: _saving ? null : _save,
      ),
      children: [
        Text(
          'Wpisz tylko te wymiary, które znasz.',
          style: context.typo.small.copyWith(color: colors.ink2),
        ),
        const Gap(16),
        for (var i = 0; i < types.length; i += 2) ...[
          if (i > 0) const Gap(8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _measurementInput(types[i])),
              const Gap(8),
              Expanded(
                child: i + 1 < types.length
                    ? _measurementInput(types[i + 1])
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ],
        if (_error != null) ...[
          const Gap(16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, size: 16, color: colors.ink),
              const Gap(8),
              Expanded(
                child: Text(
                  _error!,
                  style: context.typo.small.copyWith(color: colors.ink),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _measurementInput(MeasurementType type) {
    return FormInput(
      fieldKey: ValueKey('measurement-${type.name}'),
      label: type.label,
      controller: _measurements[type]!,
      suffix: 'cm',
      isMeasurement: true,
      hasError: _invalid.contains(type),
    );
  }

  Widget _buildCodeStep(BuildContext context) {
    final colors = context.colors;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Gap(16),
          HeroNote(
            title: '#${_code ?? ''}',
            subtitle: 'wrzuć go do ogłoszenia',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FormButton(
                  label: _copied ? 'Skopiowano' : 'Kopiuj kod',
                  icon: _copied ? Icons.check : Icons.copy,
                  onPressed: _copyCode,
                ),
                const Gap(24),
                Text(
                  'Dodaj go do ogłoszenia',
                  style: context.typo.label.copyWith(color: colors.ink),
                ),
                const Gap(4),
                Text(
                  'Wklej kod w opisie ogłoszenia. Kupujący wpisze go '
                  'w FitCheck i sprawdzi, czy ubranie będzie pasować.',
                  style: context.typo.small.copyWith(color: colors.ink2),
                ),
                const Gap(16),
                Text(
                  'Zapisane wymiary',
                  style: context.typo.label.copyWith(color: colors.ink),
                ),
                const Gap(4),
                Text(
                  _savedSummary(),
                  style: context.typo.small.copyWith(color: colors.ink2),
                ),
                const Gap(24),
                FormButton(
                  label: 'Dodaj kolejne ubranie',
                  icon: Icons.photo_camera_outlined,
                  variant: FormButtonVariant.ghost,
                  size: FormButtonSize.medium,
                  onPressed: _restart,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// e.g. "Szerokość w klatce 52,5 cm, długość rękawa 62 cm".
  String _savedSummary() {
    final saved = _saved;
    if (saved == null) return '';
    final parts = [
      for (final MapEntry(key: type, value: cm) in saved.measurementsCm.entries)
        '${type.label.toLowerCase()} ${_formatCm(cm)} cm',
    ];
    final text = parts.join(', ');
    final withSize = saved.sizeLabel == null
        ? text
        : 'Rozmiar ${saved.sizeLabel}, $text';
    return '${saved.category.label}: $withSize';
  }

  static String _formatCm(double value) {
    final text = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toString();
    return text.replaceAll('.', ',');
  }
}

/// 44 px square icon button used in the tab header.
class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 44,
      child: IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        icon: Icon(icon, size: 24, color: context.colors.ink),
      ),
    );
  }
}
