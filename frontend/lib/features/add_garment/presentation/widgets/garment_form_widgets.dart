import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/theme_context_extension.dart';

/// Visual style of [FormButton] (Figma "Przycisk").
enum FormButtonVariant { primary, secondary, ghost }

/// Size of [FormButton]: L is 56 px high, M is 44 px.
enum FormButtonSize { large, medium }

/// Square-cornered button matching the Figma "Przycisk" component.
class FormButton extends StatelessWidget {
  const FormButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = FormButtonVariant.primary,
    this.size = FormButtonSize.large,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final FormButtonVariant variant;
  final FormButtonSize size;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final (background, foreground) = switch (variant) {
      FormButtonVariant.primary => (colors.ink, colors.inkInverse),
      FormButtonVariant.secondary => (colors.surface, colors.ink),
      FormButtonVariant.ghost => (Colors.transparent, colors.ink),
    };
    final isLarge = size == FormButtonSize.large;

    return SizedBox(
      width: double.infinity,
      height: isLarge ? 56 : 44,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledBackgroundColor: background,
          disabledForegroundColor: foreground.withValues(alpha: 0.5),
          elevation: 0,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          padding: EdgeInsets.symmetric(horizontal: isLarge ? 20 : 16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: isLarge ? 20 : 18),
              const Gap(8),
            ],
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: context.typo.label,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Step bar "Ubranie › Wymiary › Kod" (Figma "Kroki").
class FormSteps extends StatelessWidget {
  const FormSteps({super.key, required this.labels, required this.current});

  final List<String> labels;
  final int current;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Icon(Icons.chevron_right, size: 16, color: colors.ink2),
            ),
          if (i < current) ...[
            Icon(Icons.check, size: 16, color: colors.ink),
            const Gap(4),
          ],
          Container(
            padding: const EdgeInsets.only(bottom: 3),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: i == current ? colors.ink : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
            child: Text(
              labels[i],
              style: context.typo.label.copyWith(
                color: i <= current ? colors.ink : colors.ink2,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Labelled input field (Figma "Pole"): 52 px high on `surface`,
/// 2 px `ink` border when focused or invalid.
class FormInput extends StatelessWidget {
  const FormInput({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.suffix,
    this.isMeasurement = false,
    this.hasError = false,
    this.fieldKey,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? suffix;
  final bool isMeasurement;
  final bool hasError;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final valueStyle = (isMeasurement ? context.typo.figure : context.typo.body)
        .copyWith(color: colors.ink);
    final activeBorder = OutlineInputBorder(
      borderRadius: BorderRadius.zero,
      borderSide: BorderSide(color: colors.ink, width: 2),
    );
    final idleBorder = hasError
        ? activeBorder
        : const OutlineInputBorder(
            borderRadius: BorderRadius.zero,
            borderSide: BorderSide.none,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.typo.small.copyWith(color: colors.ink)),
        const Gap(6),
        SizedBox(
          height: 52,
          child: TextField(
            key: fieldKey,
            controller: controller,
            keyboardType: isMeasurement
                ? const TextInputType.numberWithOptions(decimal: true)
                : TextInputType.text,
            textInputAction: TextInputAction.next,
            style: valueStyle,
            textAlignVertical: TextAlignVertical.center,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: valueStyle.copyWith(
                color: colors.ink2.withValues(alpha: 0.45),
              ),
              suffixText: suffix,
              suffixStyle: context.typo.small.copyWith(color: colors.ink2),
              filled: true,
              fillColor: colors.surface,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              border: idleBorder,
              enabledBorder: idleBorder,
              focusedBorder: activeBorder,
            ),
          ),
        ),
      ],
    );
  }
}

/// Segmented control (Figma "Krój"): `sunken` track, active segment `ink`.
class FormSegmented<T> extends StatelessWidget {
  const FormSegmented({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onChanged,
  });

  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      color: colors.sunken,
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (final value in values)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(value),
                child: Container(
                  height: 44,
                  color: value == selected ? colors.ink : Colors.transparent,
                  alignment: Alignment.center,
                  child: Text(
                    labelOf(value),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.typo.label.copyWith(
                      color: value == selected ? colors.inkInverse : colors.ink,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Full-width yellow note with marker text and two tapes, as on the other tabs.
class HeroNote extends StatelessWidget {
  const HeroNote({super.key, required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Transform.rotate(
          angle: -0.03,
          child: Container(
            width: double.infinity,
            color: colors.noteYellow,
            margin: const EdgeInsets.only(top: 16),
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    style: context.typo.markerXl.copyWith(color: colors.ink),
                  ),
                ),
                const Gap(8),
                Text(
                  subtitle,
                  style: context.typo.markerM.copyWith(color: colors.ink),
                ),
              ],
            ),
          ),
        ),
        const Positioned(top: 8, left: -10, child: Tape(angle: -0.3)),
        const Positioned(
          top: -5,
          right: -10,
          child: Tape(angle: -0.15, width: 120),
        ),
      ],
    );
  }
}

/// Strip of semi-transparent tape stuck on a note (Figma "Taśma").
class Tape extends StatelessWidget {
  const Tape({super.key, required this.angle, this.width = 100});

  final double angle;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle,
      child: Container(width: width, height: 32, color: context.colors.tape),
    );
  }
}
