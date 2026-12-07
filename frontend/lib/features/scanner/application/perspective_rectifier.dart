import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../domain/scanner_models.dart';
import 'homography_solver.dart';

/// Decoded image together with its raw RGBA8888 pixel buffer.
class DecodedImageBundle {
  const DecodedImageBundle({
    required this.image,
    required this.rgbaBytes,
  });

  final ui.Image image;
  final Uint8List rgbaBytes;
}

/// Decodes encoded photo bytes (JPEG/PNG/HEIC/WebP) using native platform codecs
/// (automatically handling EXIF orientation) and downscales when the longest edge
/// exceeds [maxDimension] to bound memory usage.
Future<DecodedImageBundle> decodePhotoForScanner(
  Uint8List bytes, {
  int maxDimension = 2000,
}) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      final origW = descriptor.width;
      final origH = descriptor.height;
      int? targetWidth;
      int? targetHeight;

      final longest = math.max(origW, origH);
      if (longest > maxDimension) {
        if (origW >= origH) {
          targetWidth = maxDimension;
        } else {
          targetHeight = maxDimension;
        }
      }

      final codec = await descriptor.instantiateCodec(
        targetWidth: targetWidth,
        targetHeight: targetHeight,
      );
      try {
        final frame = await codec.getNextFrame();
        final image = frame.image;
        final byteData = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        if (byteData == null) {
          image.dispose();
          throw const RectificationException(
            'Nie udało się odczytać pikseli zdjęcia.',
          );
        }
        return DecodedImageBundle(
          image: image,
          rgbaBytes: byteData.buffer.asUint8List(),
        );
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

/// Rectifies a garment photo locally on-device in a background [Isolate] so that
/// the A4 plane becomes an axis-aligned top-down image with uniform [pxPerCm].
Future<RectifiedImageData> rectifyPhotoLocally({
  required Uint8List srcRgba,
  required int srcWidth,
  required int srcHeight,
  required List<ui.Offset> corners,
  required A4Orientation orientation,
  int maxOutputDimension = 1600,
  int fillR = 0xF1,
  int fillG = 0xF1,
  int fillB = 0xEE,
}) async {
  final plan = buildRectificationPlan(
    srcWidth: srcWidth,
    srcHeight: srcHeight,
    corners: corners,
    orientation: orientation,
    maxOutputDimension: maxOutputDimension,
  );

  final h = List<double>.of(plan.outToSrcHomography.m);
  final outWidth = plan.outWidth;
  final outHeight = plan.outHeight;

  final warpedRgba = await Isolate.run<Uint8List>(
    () => warpRgbaPerspective(
      srcRgba: srcRgba,
      srcWidth: srcWidth,
      srcHeight: srcHeight,
      outWidth: outWidth,
      outHeight: outHeight,
      outToSrcH: h,
      fillR: fillR,
      fillG: fillG,
      fillB: fillB,
    ),
  );

  final rectifiedImage = await _rgbaToUiImage(warpedRgba, outWidth, outHeight);

  return RectifiedImageData(
    image: rectifiedImage,
    width: outWidth,
    height: outHeight,
    pxPerCm: plan.pxPerCm,
    a4RectPx: plan.a4RectPx,
  );
}

/// Pure-Dart inverse perspective warp with bilinear interpolation on RGBA8888 buffers.
/// Safe to execute directly inside a background [Isolate].
Uint8List warpRgbaPerspective({
  required Uint8List srcRgba,
  required int srcWidth,
  required int srcHeight,
  required int outWidth,
  required int outHeight,
  required List<double> outToSrcH,
  int fillR = 0xF1,
  int fillG = 0xF1,
  int fillB = 0xEE,
}) {
  final out = Uint8List(outWidth * outHeight * 4);
  final h00 = outToSrcH[0];
  final h01 = outToSrcH[1];
  final h02 = outToSrcH[2];
  final h10 = outToSrcH[3];
  final h11 = outToSrcH[4];
  final h12 = outToSrcH[5];
  final h20 = outToSrcH[6];
  final h21 = outToSrcH[7];
  final h22 = outToSrcH[8];

  final maxSrcX = (srcWidth - 1).toDouble();
  final maxSrcY = (srcHeight - 1).toDouble();

  var dstIdx = 0;
  for (var oy = 0; oy < outHeight; oy++) {
    final dy = oy.toDouble();
    final rowX = h01 * dy + h02;
    final rowY = h11 * dy + h12;
    final rowW = h21 * dy + h22;

    for (var ox = 0; ox < outWidth; ox++) {
      final dx = ox.toDouble();
      final w = h20 * dx + rowW;
      if (w.abs() < 1e-9) {
        out[dstIdx++] = fillR;
        out[dstIdx++] = fillG;
        out[dstIdx++] = fillB;
        out[dstIdx++] = 255;
        continue;
      }

      final invW = 1.0 / w;
      var sx = (h00 * dx + rowX) * invW;
      var sy = (h10 * dx + rowY) * invW;

      if (sx < -0.5 || sy < -0.5 || sx > maxSrcX + 0.5 || sy > maxSrcY + 0.5) {
        out[dstIdx++] = fillR;
        out[dstIdx++] = fillG;
        out[dstIdx++] = fillB;
        out[dstIdx++] = 255;
        continue;
      }

      if (sx < 0) {
        sx = 0;
      } else if (sx > maxSrcX) {
        sx = maxSrcX;
      }
      if (sy < 0) {
        sy = 0;
      } else if (sy > maxSrcY) {
        sy = maxSrcY;
      }

      final x0 = sx.floor();
      final y0 = sy.floor();
      final x1 = x0 + 1 < srcWidth ? x0 + 1 : x0;
      final y1 = y0 + 1 < srcHeight ? y0 + 1 : y0;

      final fx = sx - x0;
      final fy = sy - y0;
      final oneMinusFx = 1.0 - fx;
      final oneMinusFy = 1.0 - fy;

      final w00 = oneMinusFx * oneMinusFy;
      final w10 = fx * oneMinusFy;
      final w01 = oneMinusFx * fy;
      final w11 = fx * fy;

      final row0 = y0 * srcWidth;
      final row1 = y1 * srcWidth;
      final i00 = (row0 + x0) * 4;
      final i10 = (row0 + x1) * 4;
      final i01 = (row1 + x0) * 4;
      final i11 = (row1 + x1) * 4;

      out[dstIdx++] =
          (srcRgba[i00] * w00 +
                  srcRgba[i10] * w10 +
                  srcRgba[i01] * w01 +
                  srcRgba[i11] * w11)
              .round();
      out[dstIdx++] =
          (srcRgba[i00 + 1] * w00 +
                  srcRgba[i10 + 1] * w10 +
                  srcRgba[i01 + 1] * w01 +
                  srcRgba[i11 + 1] * w11)
              .round();
      out[dstIdx++] =
          (srcRgba[i00 + 2] * w00 +
                  srcRgba[i10 + 2] * w10 +
                  srcRgba[i01 + 2] * w01 +
                  srcRgba[i11 + 2] * w11)
              .round();
      out[dstIdx++] = 255;
    }
  }

  return out;
}

Future<ui.Image> _rgbaToUiImage(Uint8List rgba, int width, int height) {
  final completer = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    rgba,
    width,
    height,
    ui.PixelFormat.rgba8888,
    completer.complete,
  );
  return completer.future;
}
