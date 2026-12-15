import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/theme_context_extension.dart';
import '../../../core/widgets/form_widgets.dart';
import '../application/wardrobe_controller.dart';
import '../data/wardrobe_repository.dart';

/// "Ubrania" tab: the user's saved garments with their share codes.
class WardrobeScreen extends ConsumerStatefulWidget {
  const WardrobeScreen({super.key});

  @override
  ConsumerState<WardrobeScreen> createState() => _WardrobeScreenState();
}

class _WardrobeScreenState extends ConsumerState<WardrobeScreen> {
  // The backend has no "sold" status yet, so that tab is always empty.
  bool _showSold = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final state = ref.watch(wardrobeControllerProvider);
    final activeCount = state.value?.length;

    return Scaffold(
      backgroundColor: colors.ground,
      body: SafeArea(
        child: RefreshIndicator(
          color: colors.ink,
          backgroundColor: colors.surface,
          onRefresh: () async {
            ref.invalidate(wardrobeControllerProvider);
            try {
              await ref.read(wardrobeControllerProvider.future);
            } catch (_) {
              // The error is shown by the screen itself.
            }
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              const Gap(16),
              const HeroNote(
                title: 'MOJE UBRANIA',
                subtitle: 'Wszystkie Twoje kody w jednym miejscu.',
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        _FilterTab(
                          label: activeCount == null
                              ? 'Aktywne'
                              : 'Aktywne ($activeCount)',
                          selected: !_showSold,
                          onTap: () => setState(() => _showSold = false),
                        ),
                        const Gap(24),
                        _FilterTab(
                          label: 'Sprzedane (0)',
                          selected: _showSold,
                          onTap: () => setState(() => _showSold = true),
                        ),
                      ],
                    ),
                    const Gap(8),
                    ...switch (state) {
                      _ when _showSold => [
                        const _Message('Nie masz sprzedanych ubrań'),
                      ],
                      AsyncData(:final value) when value.isEmpty => [
                        const _Message('Nie masz jeszcze ubrań'),
                      ],
                      AsyncData(:final value) => [
                        for (final item in value) _GarmentRow(item: item),
                      ],
                      AsyncError(:final error) => [
                        _Message(
                          error is WardrobeException
                              ? error.message
                              : 'Coś poszło nie tak. Spróbuj ponownie.',
                        ),
                        const Gap(16),
                        FormButton(
                          label: 'Spróbuj ponownie',
                          variant: FormButtonVariant.secondary,
                          onPressed: () =>
                              ref.invalidate(wardrobeControllerProvider),
                        ),
                      ],
                      _ => [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Center(
                            child: CircularProgressIndicator(color: colors.ink),
                          ),
                        ),
                      ],
                    },
                    const Gap(40),
                    Text(
                      'Masz coś jeszcze na sprzedaż?',
                      style: context.typo.heading.copyWith(color: colors.ink),
                    ),
                    const Gap(8),
                    Text(
                      'Zrób zdjęcie z kartką A4, a pomożemy Ci wyznaczyć wymiary.',
                      style: context.typo.small.copyWith(color: colors.ink2),
                    ),
                    const Gap(16),
                    FormButton(
                      label: 'Dodaj ubranie',
                      icon: Icons.photo_camera_outlined,
                      onPressed: () =>
                          StatefulNavigationShell.of(context).goBranch(1),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Filter label above the list (Figma "Filtry"): active one is underlined.
class _FilterTab extends StatelessWidget {
  const _FilterTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.only(bottom: 2),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? colors.ink : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: context.typo.label.copyWith(
            color: selected ? colors.ink : colors.ink2,
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: context.typo.body.copyWith(color: context.colors.ink2),
    ),
  );
}

/// Figma "Ubranie w liście": thumbnail, name + description, share code.
class _GarmentRow extends StatelessWidget {
  const _GarmentRow({required this.item});

  final WardrobeItem item;

  static const _measurementNames = {
    'ChestWidth': 'klatka',
    'SleeveLength': 'rękaw',
    'WaistWidth': 'pas',
    'LegLength': 'nogawka',
    'HipWidth': 'biodra',
  };

  String get _description {
    final garment = item.garment;
    final parts = <String>[
      if (garment.sizeLabel != null && garment.sizeLabel!.trim().isNotEmpty)
        'Metka ${garment.sizeLabel!.trim()}',
      for (final m in garment.measurements)
        if (_measurementNames[m.measurementTypeName] case final name?)
          '$name ${_formatCm(m.valueCm)} cm',
    ];
    return parts.join(', ');
  }

  static String _formatCm(double value) =>
      value == value.roundToDouble() ? value.round().toString() : '$value';

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final garment = item.garment;
    final name = garment.name?.trim();
    final description = _description;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            color: colors.sunken,
            alignment: Alignment.center,
            child: Icon(Icons.checkroom_outlined, size: 28, color: colors.ink2),
          ),
          const Gap(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name == null || name.isEmpty ? 'Ubranie bez nazwy' : name,
                  style: context.typo.label.copyWith(color: colors.ink),
                ),
                if (description.isNotEmpty)
                  Text(
                    description,
                    style: context.typo.small.copyWith(color: colors.ink2),
                  ),
              ],
            ),
          ),
          if (item.code != null) ...[
            const Gap(12),
            Text(
              '#${item.code}',
              style: context.typo.code.copyWith(color: colors.ink),
            ),
          ],
        ],
      ),
    );
  }
}
