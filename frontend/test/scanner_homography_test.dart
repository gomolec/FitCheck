import 'dart:typed_data';

import 'package:fitcheck/features/scanner/application/homography_solver.dart';
import 'package:fitcheck/features/scanner/application/perspective_rectifier.dart';
import 'package:fitcheck/features/scanner/application/scanner_image_exporter.dart';
import 'package:fitcheck/features/scanner/domain/scanner_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('QuadGeometry', () {
    test('accepts convex clockwise and counter-clockwise quads', () {
      const cw = [
        Offset(100, 100),
        Offset(300, 110),
        Offset(290, 400),
        Offset(90, 380),
      ];
      final ccw = cw.reversed.toList();

      expect(QuadGeometry.isValidConvexQuad(cw), isTrue);
      expect(QuadGeometry.isValidConvexQuad(ccw), isTrue);
    });

    test('rejects concave, self-intersecting, and tiny quads', () {
      // Self-intersecting bowtie.
      const bowtie = [
        Offset(100, 100),
        Offset(300, 300),
        Offset(300, 100),
        Offset(100, 300),
      ];
      // Concave chevron.
      const concave = [
        Offset(100, 100),
        Offset(300, 100),
        Offset(180, 180),
        Offset(100, 300),
      ];
      // Degenerate tiny quad (< 100 px^2).
      const tiny = [
        Offset(10, 10),
        Offset(12, 10),
        Offset(12, 12),
        Offset(10, 12),
      ];

      expect(QuadGeometry.isValidConvexQuad(bowtie), isFalse);
      expect(QuadGeometry.isValidConvexQuad(concave), isFalse);
      expect(QuadGeometry.isValidConvexQuad(tiny), isFalse);
    });

    test('canonicalizes winding clockwise starting from top-left', () {
      const rotatedCcw = [
        Offset(300, 400), // BR
        Offset(300, 100), // TR
        Offset(100, 100), // TL
        Offset(100, 400), // BL
      ];

      final canonical = QuadGeometry.canonicalizeClockwise(rotatedCcw);
      expect(canonical[0], const Offset(100, 100));
      expect(canonical[1], const Offset(300, 100));
      expect(canonical[2], const Offset(300, 400));
      expect(canonical[3], const Offset(100, 400));
    });

    test('detects portrait vs landscape A4 orientation', () {
      const portrait = [
        Offset(100, 100),
        Offset(310, 100),
        Offset(310, 397),
        Offset(100, 397),
      ];
      const landscape = [
        Offset(100, 100),
        Offset(397, 100),
        Offset(397, 310),
        Offset(100, 310),
      ];

      expect(
        QuadGeometry.detectA4Orientation(portrait),
        A4Orientation.portrait,
      );
      expect(
        QuadGeometry.detectA4Orientation(landscape),
        A4Orientation.landscape,
      );
    });
  });

  group('HomographyMatrix & buildRectificationPlan', () {
    test('recovers exact real-world cm dimensions under strong perspective tilt', () {
      // Simulate a tilted camera viewing a flat floor plane in cm:
      // world (X, Y) in cm -> image pixel (u, v) via a known projective transform.
      final worldToCam = HomographyMatrix(const [
        11.2, 0.45, 220.0,
        -0.35, 10.6, 180.0,
        0.00055, 0.0014, 1.0,
      ]);

      // Real A4 sheet (21.0 x 29.7 cm) placed at world origin.
      const a4World = [
        Offset(0, 0),
        Offset(21.0, 0),
        Offset(21.0, 29.7),
        Offset(0, 29.7),
      ];
      final a4Image = [for (final p in a4World) worldToCam.project(p)!];

      // Synthetic garment (55.0 cm wide x 70.0 cm long) lying next to the A4 sheet.
      const garmentTL = Offset(30.0, 5.0);
      const garmentTR = Offset(85.0, 5.0);
      const garmentBR = Offset(85.0, 75.0);
      const garmentBL = Offset(30.0, 75.0);

      final imgTL = worldToCam.project(garmentTL)!;
      final imgTR = worldToCam.project(garmentTR)!;
      final imgBR = worldToCam.project(garmentBR)!;
      final imgBL = worldToCam.project(garmentBL)!;

      final plan = buildRectificationPlan(
        srcWidth: 1600,
        srcHeight: 1200,
        corners: a4Image,
        orientation: A4Orientation.portrait,
        maxOutputDimension: 1600,
      );

      // Verify A4 sheet dimensions on rectified output match 21.0 x 29.7 cm.
      expect(
        plan.a4RectPx.width / plan.pxPerCm,
        closeTo(21.0, 0.01),
      );
      expect(
        plan.a4RectPx.height / plan.pxPerCm,
        closeTo(29.7, 0.01),
      );

      // Verify garment width & height recovered through srcToCmHomography.
      final recTL = plan.srcToCmHomography.project(imgTL)!;
      final recTR = plan.srcToCmHomography.project(imgTR)!;
      final recBR = plan.srcToCmHomography.project(imgBR)!;
      final recBL = plan.srcToCmHomography.project(imgBL)!;

      expect((recTR - recTL).distance, closeTo(55.0, 0.05));
      expect((recBR - recTR).distance, closeTo(70.0, 0.05));
      expect((recBL - recTL).distance, closeTo(70.0, 0.05));
      expect((recBR - recTL).distance, closeTo(89.022, 0.05));

      // Verify inverse homography maps output A4 corners back to exact source A4 corners.
      final outA4 = [
        plan.a4RectPx.topLeft,
        plan.a4RectPx.topRight,
        plan.a4RectPx.bottomRight,
        plan.a4RectPx.bottomLeft,
      ];
      final orderedA4 = QuadGeometry.canonicalizeClockwise(a4Image);
      for (var i = 0; i < 4; i++) {
        final back = plan.outToSrcHomography.project(outA4[i])!;
        expect(back.dx, closeTo(orderedA4[i].dx, 0.05));
        expect(back.dy, closeTo(orderedA4[i].dy, 0.05));
      }
    });

    test('throws RectificationException when camera tilt crosses horizon', () {
      // Extreme trapezoid where top edge is severely foreshortened near horizon.
      const extremeCorners = [
        Offset(490, 420),
        Offset(510, 420),
        Offset(700, 900),
        Offset(300, 900),
      ];

      expect(
        () => buildRectificationPlan(
          srcWidth: 1000,
          srcHeight: 1000,
          corners: extremeCorners,
          orientation: A4Orientation.portrait,
        ),
        throwsA(isA<RectificationException>()),
      );
    });
  });

  group('warpRgbaPerspective', () {
    test('rectifies a painted A4 quad to exact axis-aligned a4RectPx', () {
      const srcW = 400;
      const srcH = 300;
      final srcRgba = Uint8List(srcW * srcH * 4);

      // Paint background dark gray (40, 40, 40, 255).
      for (var i = 0; i < srcRgba.length; i += 4) {
        srcRgba[i] = 40;
        srcRgba[i + 1] = 40;
        srcRgba[i + 2] = 40;
        srcRgba[i + 3] = 255;
      }

      // Paint a bright white A4-proportioned rectangle at (100..205, 50..198).
      const a4Left = 100;
      const a4Top = 50;
      const a4Right = 205;
      const a4Bottom = 198;
      for (var y = a4Top; y <= a4Bottom; y++) {
        for (var x = a4Left; x <= a4Right; x++) {
          final idx = (y * srcW + x) * 4;
          srcRgba[idx] = 250;
          srcRgba[idx + 1] = 250;
          srcRgba[idx + 2] = 250;
          srcRgba[idx + 3] = 255;
        }
      }

      final plan = buildRectificationPlan(
        srcWidth: srcW,
        srcHeight: srcH,
        corners: const [
          Offset(100, 50),
          Offset(205, 50),
          Offset(205, 198),
          Offset(100, 198),
        ],
        orientation: A4Orientation.portrait,
        maxOutputDimension: 400,
      );

      final warped = warpRgbaPerspective(
        srcRgba: srcRgba,
        srcWidth: srcW,
        srcHeight: srcH,
        outWidth: plan.outWidth,
        outHeight: plan.outHeight,
        outToSrcH: plan.outToSrcHomography.m,
      );

      // Center of rectified a4RectPx should be bright white (~250).
      final cx = plan.a4RectPx.center.dx.round();
      final cy = plan.a4RectPx.center.dy.round();
      final centerIdx = (cy * plan.outWidth + cx) * 4;
      expect(warped[centerIdx], greaterThan(240));
      expect(warped[centerIdx + 1], greaterThan(240));
      expect(warped[centerIdx + 2], greaterThan(240));

      // Pixel well outside A4 should remain dark background (~40).
      final bgIdx = (10 * plan.outWidth + 10) * 4;
      expect(warped[bgIdx], lessThan(60));
      expect(warped[0], lessThan(60));
    });
  });

  group('formatMeasurementCm', () {
    test('formats cm with Polish comma and 1 decimal place', () {
      expect(formatMeasurementCm(21.0), '21,0 cm');
      expect(formatMeasurementCm(52.44), '52,4 cm');
      expect(formatMeasurementCm(29.74), '29,7 cm');
    });
  });
}
