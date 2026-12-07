import 'dart:math' as math;
import 'dart:ui';

import '../domain/scanner_models.dart';

/// 3×3 projective homography matrix stored in row-major order.
class HomographyMatrix {
  HomographyMatrix(this.m) : assert(m.length == 9);

  /// 9 matrix entries `[h00, h01, h02, h10, h11, h12, h20, h21, h22]`.
  final List<double> m;

  /// Projects a 2D point [p] through this homography.
  /// Returns `null` when the point lies on the vanishing line (`w ≈ 0`).
  Offset? project(Offset p) {
    final w = projectW(p);
    if (w.abs() < 1e-9) return null;
    final x = (m[0] * p.dx + m[1] * p.dy + m[2]) / w;
    final y = (m[3] * p.dx + m[4] * p.dy + m[5]) / w;
    return Offset(x, y);
  }

  /// Homogeneous scale denominator `w = h20*x + h21*y + h22`.
  double projectW(Offset p) => m[6] * p.dx + m[7] * p.dy + m[8];

  /// Returns a sign-flipped copy of this matrix (projectively identical).
  HomographyMatrix negated() =>
      HomographyMatrix([for (final v in m) -v]);

  /// Computes a 3×3 homography mapping 4 source points [src] to 4 destination
  /// points [dst] using Hartley-normalized Direct Linear Transform (DLT).
  ///
  /// Returns `null` if the point configuration is degenerate (e.g. collinear).
  static HomographyMatrix? compute(List<Offset> src, List<Offset> dst) {
    if (src.length != 4 || dst.length != 4) return null;

    final normSrc = _Normalization.fromPoints(src);
    final normDst = _Normalization.fromPoints(dst);
    if (normSrc == null || normDst == null) return null;

    final s = [for (final p in src) normSrc.apply(p)];
    final d = [for (final p in dst) normDst.apply(p)];

    // Build 8x9 augmented linear system A * h = b with h22 = 1.
    final aug = List<List<double>>.generate(8, (_) => List<double>.filled(9, 0));
    for (var i = 0; i < 4; i++) {
      final sx = s[i].dx;
      final sy = s[i].dy;
      final dx = d[i].dx;
      final dy = d[i].dy;

      final r1 = aug[2 * i];
      r1[0] = sx;
      r1[1] = sy;
      r1[2] = 1;
      r1[6] = -dx * sx;
      r1[7] = -dx * sy;
      r1[8] = dx;

      final r2 = aug[2 * i + 1];
      r2[3] = sx;
      r2[4] = sy;
      r2[5] = 1;
      r2[6] = -dy * sx;
      r2[7] = -dy * sy;
      r2[8] = dy;
    }

    final h = _solveLinearSystem(aug);
    if (h == null) return null;

    final hNorm = <double>[h[0], h[1], h[2], h[3], h[4], h[5], h[6], h[7], 1.0];

    // Un-normalize: H = T_dst^-1 * H_norm * T_src.
    final tmp = _mul3x3(hNorm, normSrc.matrix);
    final result = _mul3x3(normDst.inverseMatrix, tmp);

    // Normalize scale so h22 = 1 when safely non-zero.
    final scale = result[8].abs() > 1e-9 ? result[8] : 1.0;
    return HomographyMatrix([for (final v in result) v / scale]);
  }
}

/// Geometry utilities for validating and canonicalizing the 4 A4 reference corners.
abstract final class QuadGeometry {
  static const double minQuadAreaPx = 100.0;

  /// Signed area of a 4-vertex polygon in screen coordinates (x right, y down).
  /// Positive indicates clockwise winding (TL → TR → BR → BL).
  static double signedArea(List<Offset> pts) {
    if (pts.length != 4) return 0;
    var sum = 0.0;
    for (var i = 0; i < 4; i++) {
      final a = pts[i];
      final b = pts[(i + 1) % 4];
      sum += a.dx * b.dy - b.dx * a.dy;
    }
    return sum * 0.5;
  }

  /// Returns `true` when [pts] has 4 vertices forming a strictly convex,
  /// non-self-intersecting quadrilateral with area above [minQuadAreaPx].
  static bool isValidConvexQuad(List<Offset> pts) {
    if (pts.length != 4) return false;
    if (signedArea(pts).abs() < minQuadAreaPx) return false;

    double? sign;
    for (var i = 0; i < 4; i++) {
      final a = pts[i];
      final b = pts[(i + 1) % 4];
      final c = pts[(i + 2) % 4];
      final ab = b - a;
      final bc = c - b;
      final cross = ab.dx * bc.dy - ab.dy * bc.dx;
      if (cross.abs() < 1e-3) return false;
      if (sign == null) {
        sign = cross > 0 ? 1.0 : -1.0;
      } else if ((cross > 0 ? 1.0 : -1.0) != sign) {
        return false;
      }
    }
    return true;
  }

  /// Returns the 4 corners ordered clockwise starting from the top-left corner.
  static List<Offset> canonicalizeClockwise(List<Offset> pts) {
    assert(pts.length == 4);
    final clockwise = signedArea(pts) >= 0
        ? List<Offset>.of(pts)
        : <Offset>[pts[0], pts[3], pts[2], pts[1]];

    // Rotate cyclic order so index 0 is closest to the top-left (min x + y).
    var topLeftIdx = 0;
    var bestScore = clockwise[0].dx + clockwise[0].dy;
    for (var i = 1; i < 4; i++) {
      final score = clockwise[i].dx + clockwise[i].dy;
      if (score < bestScore) {
        bestScore = score;
        topLeftIdx = i;
      }
    }

    return [
      for (var i = 0; i < 4; i++) clockwise[(topLeftIdx + i) % 4],
    ];
  }

  /// Estimates whether the marked A4 sheet is positioned vertically or horizontally.
  static A4Orientation detectA4Orientation(List<Offset> corners) {
    if (corners.length != 4) return A4Orientation.portrait;
    final ordered = canonicalizeClockwise(corners);
    final topBottomAvg =
        ((ordered[1] - ordered[0]).distance +
            (ordered[2] - ordered[3]).distance) /
        2;
    final leftRightAvg =
        ((ordered[3] - ordered[0]).distance +
            (ordered[2] - ordered[1]).distance) /
        2;
    return leftRightAvg >= topBottomAvg
        ? A4Orientation.portrait
        : A4Orientation.landscape;
  }

  /// Centroid of the 4 points.
  static Offset centroid(List<Offset> pts) {
    var x = 0.0;
    var y = 0.0;
    for (final p in pts) {
      x += p.dx;
      y += p.dy;
    }
    return Offset(x / pts.length, y / pts.length);
  }
}

/// Complete geometric plan for rectifying a source photo into a uniform top-down view.
class RectificationPlan {
  const RectificationPlan({
    required this.outWidth,
    required this.outHeight,
    required this.pxPerCm,
    required this.a4RectPx,
    required this.outToSrcHomography,
    required this.srcToCmHomography,
  });

  final int outWidth;
  final int outHeight;
  final double pxPerCm;
  final Rect a4RectPx;

  /// Inverse homography mapping rectified output pixels -> source image pixels.
  final HomographyMatrix outToSrcHomography;

  /// Forward homography mapping source image pixels -> world coordinates in cm.
  final HomographyMatrix srcToCmHomography;
}

/// Exception thrown when the marked A4 geometry cannot be rectified safely.
class RectificationException implements Exception {
  const RectificationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Computes a safe [RectificationPlan] from the source image dimensions and the
/// 4 user-marked corners of the A4 reference sheet.
RectificationPlan buildRectificationPlan({
  required int srcWidth,
  required int srcHeight,
  required List<Offset> corners,
  required A4Orientation orientation,
  int maxOutputDimension = 1600,
}) {
  if (!QuadGeometry.isValidConvexQuad(corners)) {
    throw const RectificationException(
      'Zaznaczony kształt musi być wypukłym czworokątem (krawędzie nie mogą się przecinać).',
    );
  }

  final orderedCorners = QuadGeometry.canonicalizeClockwise(corners);
  final dstA4Cm = <Offset>[
    Offset.zero,
    Offset(orientation.widthCm, 0),
    Offset(orientation.widthCm, orientation.heightCm),
    Offset(0, orientation.heightCm),
  ];

  var hImgToCm = HomographyMatrix.compute(orderedCorners, dstA4Cm);
  if (hImgToCm == null) {
    throw const RectificationException(
      'Nie udało się wyznaczyć perspektywy. Popraw położenie rogów kartki A4.',
    );
  }

  // Ensure positive homogeneous scale at the A4 sheet center.
  final centerW = hImgToCm.projectW(QuadGeometry.centroid(orderedCorners));
  if (centerW.abs() < 1e-9) {
    throw const RectificationException(
      'Nie udało się wyznaczyć perspektywy dla zaznaczonych punktów.',
    );
  }
  if (centerW < 0) {
    hImgToCm = hImgToCm.negated();
  }
  final positiveCenterW = hImgToCm.projectW(
    QuadGeometry.centroid(orderedCorners),
  );

  // Project the 4 corners of the source image into real-world cm.
  final imageCorners = <Offset>[
    Offset.zero,
    Offset(srcWidth.toDouble(), 0),
    Offset(srcWidth.toDouble(), srcHeight.toDouble()),
    Offset(0, srcHeight.toDouble()),
  ];

  var minX = double.infinity;
  var maxX = double.negativeInfinity;
  var minY = double.infinity;
  var maxY = double.negativeInfinity;

  for (final corner in imageCorners) {
    final w = hImgToCm.projectW(corner);
    if (w <= positiveCenterW * 0.12) {
      throw const RectificationException(
        'Zbyt ostry kąt zdjęcia — perspektywy nie da się bezpiecznie wyprostować. '
        'Zrób zdjęcie bardziej z góry nad ubraniem.',
      );
    }
    final projected = hImgToCm.project(corner);
    if (projected == null ||
        !projected.dx.isFinite ||
        !projected.dy.isFinite) {
      throw const RectificationException(
        'Zbyt ostry kąt zdjęcia — spróbuj ustawić telefon bardziej równolegle do ubrania.',
      );
    }
    minX = math.min(minX, projected.dx);
    maxX = math.max(maxX, projected.dx);
    minY = math.min(minY, projected.dy);
    maxY = math.max(maxY, projected.dy);
  }

  final worldW = maxX - minX;
  final worldH = maxY - minY;
  if (worldW <= 0 || worldH <= 0 || worldW > 550 || worldH > 550) {
    throw const RectificationException(
      'Zbyt duże zniekształcenie perspektywy lub za mały wzorzec A4 na zdjęciu. '
      'Popraw rogi kartki lub zrób zdjęcie bardziej z góry.',
    );
  }

  final pxPerCm = maxOutputDimension / math.max(worldW, worldH);
  final outWidth = (worldW * pxPerCm).round().clamp(1, maxOutputDimension);
  final outHeight = (worldH * pxPerCm).round().clamp(1, maxOutputDimension);

  final a4RectPx = Rect.fromLTWH(
    (0.0 - minX) * pxPerCm,
    (0.0 - minY) * pxPerCm,
    orientation.widthCm * pxPerCm,
    orientation.heightCm * pxPerCm,
  );

  // Direct inverse homography from output rectified A4 corners -> source A4 corners.
  final outA4Corners = <Offset>[
    a4RectPx.topLeft,
    a4RectPx.topRight,
    a4RectPx.bottomRight,
    a4RectPx.bottomLeft,
  ];
  final hOutToSrc = HomographyMatrix.compute(outA4Corners, orderedCorners);
  if (hOutToSrc == null) {
    throw const RectificationException(
      'Nie udało się przygotować transformacji wyprostowania zdjęcia.',
    );
  }

  return RectificationPlan(
    outWidth: outWidth,
    outHeight: outHeight,
    pxPerCm: pxPerCm,
    a4RectPx: a4RectPx,
    outToSrcHomography: hOutToSrc,
    srcToCmHomography: hImgToCm,
  );
}

class _Normalization {
  const _Normalization({
    required this.cx,
    required this.cy,
    required this.scale,
  });

  final double cx;
  final double cy;
  final double scale;

  static _Normalization? fromPoints(List<Offset> pts) {
    var cx = 0.0;
    var cy = 0.0;
    for (final p in pts) {
      cx += p.dx;
      cy += p.dy;
    }
    cx /= pts.length;
    cy /= pts.length;

    var avgDist = 0.0;
    for (final p in pts) {
      final dx = p.dx - cx;
      final dy = p.dy - cy;
      avgDist += math.sqrt(dx * dx + dy * dy);
    }
    avgDist /= pts.length;
    if (avgDist < 1e-9) return null;

    return _Normalization(cx: cx, cy: cy, scale: math.sqrt2 / avgDist);
  }

  Offset apply(Offset p) => Offset((p.dx - cx) * scale, (p.dy - cy) * scale);

  List<double> get matrix => <double>[
    scale,
    0,
    -scale * cx,
    0,
    scale,
    -scale * cy,
    0,
    0,
    1,
  ];

  List<double> get inverseMatrix {
    final inv = 1.0 / scale;
    return <double>[inv, 0, cx, 0, inv, cy, 0, 0, 1];
  }
}

List<double>? _solveLinearSystem(List<List<double>> aug) {
  final n = aug.length;
  for (var col = 0; col < n; col++) {
    // Partial pivoting.
    var pivotRow = col;
    var maxVal = aug[col][col].abs();
    for (var row = col + 1; row < n; row++) {
      final v = aug[row][col].abs();
      if (v > maxVal) {
        maxVal = v;
        pivotRow = row;
      }
    }
    if (maxVal < 1e-12) return null;

    if (pivotRow != col) {
      final tmp = aug[col];
      aug[col] = aug[pivotRow];
      aug[pivotRow] = tmp;
    }

    final pivot = aug[col][col];
    for (var j = col; j <= n; j++) {
      aug[col][j] /= pivot;
    }

    for (var row = 0; row < n; row++) {
      if (row == col) continue;
      final factor = aug[row][col];
      if (factor == 0) continue;
      for (var j = col; j <= n; j++) {
        aug[row][j] -= factor * aug[col][j];
      }
    }
  }

  return [for (var i = 0; i < n; i++) aug[i][n]];
}

List<double> _mul3x3(List<double> a, List<double> b) {
  final out = List<double>.filled(9, 0);
  for (var r = 0; r < 3; r++) {
    for (var c = 0; c < 3; c++) {
      out[r * 3 + c] =
          a[r * 3] * b[c] +
          a[r * 3 + 1] * b[3 + c] +
          a[r * 3 + 2] * b[6 + c];
    }
  }
  return out;
}
