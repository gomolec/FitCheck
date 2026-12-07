import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fitcheck/core/theme/app_theme.dart';
import 'package:fitcheck/features/scanner/application/scanner_controller.dart';
import 'package:fitcheck/features/scanner/domain/scanner_models.dart';
import 'package:fitcheck/features/scanner/presentation/garment_scanner_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Generates a synthetic 400x300 PNG containing a white A4-proportioned sheet.
Future<Uint8List> _createSyntheticGarmentPng() async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, 400, 300));
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 400, 300),
    Paint()..color = const Color(0xFF444444),
  );
  // White A4 sheet (105 x 148.5 px -> 5 px/cm).
  canvas.drawRect(
    const Rect.fromLTWH(40, 40, 105, 149),
    Paint()..color = const Color(0xFFFFFFFF),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(400, 300);
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}

void main() {
  testWidgets('GarmentScannerScreen renders initial photo step and 4-step bar', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: const GarmentScannerScreen(),
        ),
      ),
    );

    expect(find.text('Skaner ubrań'), findsOneWidget);
    expect(find.text('1. Zdjęcie'), findsOneWidget);
    expect(find.text('2. Wzorzec A4'), findsOneWidget);
    expect(find.text('3. Miarki'), findsOneWidget);
    expect(find.text('4. Zapis'), findsOneWidget);
    expect(find.text('Wybierz z galerii'), findsOneWidget);
    expect(find.text('Zrób zdjęcie aparatem'), findsOneWidget);
  });

  testWidgets('full scanner pipeline: load -> rectify -> measure -> export PNG', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const GarmentScannerScreen(),
        ),
      ),
    );

    final controller = container.read(scannerControllerProvider.notifier);

    // 1. Load synthetic garment photo bytes.
    await tester.runAsync(() async {
      final pngBytes = await _createSyntheticGarmentPng();
      await controller.loadPhotoBytes(pngBytes);
    });
    await tester.pumpAndSettle();

    expect(
      container.read(scannerControllerProvider).step,
      ScannerStep.calibrate,
    );
    expect(find.text('Wyprostuj i przejdź dalej'), findsOneWidget);

    // 2. Place corners onto the painted A4 rectangle (40..145, 40..189).
    controller.updateCorner(0, const Offset(40, 40));
    controller.updateCorner(1, const Offset(145, 40));
    controller.updateCorner(2, const Offset(145, 189));
    controller.updateCorner(3, const Offset(40, 189));
    await tester.pump();

    // 3. Rectify locally in isolate.
    await tester.runAsync(() async {
      await controller.rectifyAndContinue();
    });
    await tester.pumpAndSettle();

    final afterRectify = container.read(scannerControllerProvider);
    expect(afterRectify.step, ScannerStep.measure);
    expect(afterRectify.rectified, isNotNull);

    // 4. Add a measurement line matching the A4 short edge (21.0 cm).
    final a4 = afterRectify.rectified!.a4RectPx;
    controller.addMeasurementLine();
    final lineId = container.read(scannerControllerProvider).lines.first.id;
    controller.updateLineEndpoint(
      lineId: lineId,
      isStart: true,
      imagePosition: a4.topLeft,
    );
    controller.updateLineEndpoint(
      lineId: lineId,
      isStart: false,
      imagePosition: a4.topRight,
    );
    await tester.pump();

    final measuredCm = container
        .read(scannerControllerProvider)
        .lines
        .first
        .lengthCm(afterRectify.rectified!.pxPerCm);
    expect(measuredCm, closeTo(21.0, 0.1));
    expect(find.text('#1 · 21,0 cm'), findsOneWidget);

    // 5. Render final PNG with baked measurements.
    await tester.runAsync(() async {
      await controller.renderExportAndContinue();
    });
    await tester.pumpAndSettle();

    final exported = container.read(scannerControllerProvider);
    expect(exported.step, ScannerStep.export);
    expect(exported.exportedPng, isNotNull);
    expect(exported.exportedPng!.length, greaterThan(100));
    // Verify PNG magic signature: 0x89 P N G.
    expect(exported.exportedPng!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    expect(find.text('Zapisz w galerii'), findsOneWidget);
    expect(find.text('Udostępnij'), findsOneWidget);
  });
}
