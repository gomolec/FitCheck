import 'dart:math';

import 'package:fitcheck/core/theme/app_theme.dart';
import 'package:fitcheck/features/add_garment/data/garment_repository.dart';
import 'package:fitcheck/features/add_garment/domain/garment.dart';
import 'package:fitcheck/features/add_garment/presentation/add_garment_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Finder _measurementField(MeasurementType type) =>
    find.byKey(ValueKey('measurement-${type.name}'));

Future<void> _openMeasurementsStep(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(theme: AppTheme.light, home: const AddGarmentScreen()),
    ),
  );
  await tester.tap(find.text('Dalej'));
  await tester.pumpAndSettle();
}

void main() {
  test('repository returns codes in FC-0000 format', () async {
    final repo = GarmentRepository(random: Random(1));
    final code = await repo.save(
      const NewGarment(
        category: GarmentCategory.tshirt,
        measurementsCm: {MeasurementType.chestWidth: 52},
      ),
    );
    expect(code, matches(RegExp(r'^FC-\d{4}$')));
  });

  testWidgets('saving without measurements shows an error', (tester) async {
    await _openMeasurementsStep(tester);

    await tester.tap(find.text('Wygeneruj kod'));
    await tester.pumpAndSettle();

    expect(find.text('Podaj przynajmniej jeden wymiar.'), findsOneWidget);
  });

  testWidgets('invalid measurement shows an error', (tester) async {
    await _openMeasurementsStep(tester);

    await tester.enterText(
      _measurementField(MeasurementType.chestWidth),
      'abc',
    );
    await tester.tap(find.text('Wygeneruj kod'));
    await tester.pumpAndSettle();

    expect(
      find.text('Wymiary muszą być liczbami większymi od 0.'),
      findsOneWidget,
    );
  });

  testWidgets('saving measurements shows the share code', (tester) async {
    await _openMeasurementsStep(tester);

    await tester.enterText(
      _measurementField(MeasurementType.chestWidth),
      '52,5',
    );
    await tester.tap(find.text('Wygeneruj kod'));
    await tester.pumpAndSettle();

    expect(find.textContaining(RegExp(r'^#FC-\d{4}$')), findsOneWidget);
    expect(find.text('Kopiuj kod'), findsOneWidget);
    expect(find.textContaining('szerokość w klatce 52,5 cm'), findsOneWidget);
  });

  testWidgets('"Dodaj kolejne ubranie" restarts the form', (tester) async {
    await _openMeasurementsStep(tester);
    await tester.enterText(_measurementField(MeasurementType.chestWidth), '52');
    await tester.tap(find.text('Wygeneruj kod'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Dodaj kolejne ubranie'));
    await tester.tap(find.text('Dodaj kolejne ubranie'));
    await tester.pumpAndSettle();

    expect(find.text('Dalej'), findsOneWidget);
    await tester.tap(find.text('Dalej'));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(
      _measurementField(MeasurementType.chestWidth),
    );
    expect(field.controller!.text, isEmpty);
  });
}
