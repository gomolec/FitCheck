import 'package:dio/dio.dart';
import 'package:fitcheck/core/theme/app_theme.dart';
import 'package:fitcheck/features/wardrobe/data/wardrobe_repository.dart';
import 'package:fitcheck/features/wardrobe/domain/garment.dart';
import 'package:fitcheck/features/wardrobe/presentation/wardrobe_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeRepository extends WardrobeRepository {
  _FakeRepository({this.garments = const [], this.codes = const {}, this.error})
    : super(Dio());

  final List<Garment> garments;
  final Map<String, String?> codes;
  final WardrobeException? error;

  @override
  Future<List<Garment>> fetchGarments() async {
    if (error != null) throw error!;
    return garments;
  }

  @override
  Future<String?> fetchActiveCode(String garmentId) async => codes[garmentId];
}

Garment _garment(String id, {String? name, String? size}) => Garment(
  id: id,
  name: name,
  sizeLabel: size,
  createdAt: DateTime(2026, 1, 1),
  measurements: const [
    GarmentMeasurement(measurementTypeName: 'ChestWidth', valueCm: 52.5),
    GarmentMeasurement(measurementTypeName: 'SleeveLength', valueCm: 62),
  ],
);

Future<void> _pump(WidgetTester tester, WardrobeRepository repository) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [wardrobeRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(theme: AppTheme.light, home: const WardrobeScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows garment names and codes', (tester) async {
    await _pump(
      tester,
      _FakeRepository(
        garments: [
          _garment('1', name: 'Bluza', size: 'M'),
          _garment('2', name: 'Koszula'),
        ],
        codes: {'1': '7KQ2M9XA', '2': 'ABCD1234'},
      ),
    );

    expect(find.text('Bluza'), findsOneWidget);
    expect(find.text('Koszula'), findsOneWidget);
    expect(find.text('#7KQ2M9XA'), findsOneWidget);
    expect(find.text('#ABCD1234'), findsOneWidget);
    expect(find.text('Metka M, klatka 52.5 cm, rękaw 62 cm'), findsOneWidget);
  });

  testWidgets('unnamed garment without code shows fallback name only', (
    tester,
  ) async {
    await _pump(tester, _FakeRepository(garments: [_garment('1')]));

    expect(find.text('Ubranie bez nazwy'), findsOneWidget);
    expect(find.textContaining('#'), findsNothing);
  });

  testWidgets('empty list shows empty state', (tester) async {
    await _pump(tester, _FakeRepository());

    expect(find.text('Nie masz jeszcze ubrań'), findsOneWidget);
  });

  testWidgets('repository error shows message and retry button', (
    tester,
  ) async {
    await _pump(
      tester,
      _FakeRepository(error: const WardrobeException('Brak połączenia.')),
    );

    expect(find.text('Brak połączenia.'), findsOneWidget);
    expect(find.text('Spróbuj ponownie'), findsOneWidget);
  });

  testWidgets('sold tab shows empty state', (tester) async {
    await _pump(
      tester,
      _FakeRepository(garments: [_garment('1', name: 'Bluza')]),
    );

    expect(find.text('Aktywne (1)'), findsOneWidget);
    await tester.tap(find.text('Sprzedane (0)'));
    await tester.pumpAndSettle();

    expect(find.text('Nie masz sprzedanych ubrań'), findsOneWidget);
    expect(find.text('Bluza'), findsNothing);
  });
}
