import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Active step in the garment scanner prototype wizard.
enum ScannerStep {
  photo('Zdjęcie'),
  calibrate('Wzorzec A4'),
  measure('Miarki'),
  export('Zapis');

  const ScannerStep(this.label);

  final String label;
}

/// Physical orientation of the A4 reference sheet (`21.0 x 29.7 cm`).
enum A4Orientation {
  portrait(widthCm: 21.0, heightCm: 29.7, label: 'Pionowo (21 × 29,7 cm)'),
  landscape(widthCm: 29.7, heightCm: 21.0, label: 'Poziomo (29,7 × 21 cm)');

  const A4Orientation({
    required this.widthCm,
    required this.heightCm,
    required this.label,
  });

  final double widthCm;
  final double heightCm;
  final String label;
}

/// A single measurement ruler placed on the rectified image in image-pixel coordinates.
@immutable
class MeasurementLine {
  const MeasurementLine({
    required this.id,
    required this.start,
    required this.end,
  });

  final String id;
  final Offset start;
  final Offset end;

  double get lengthPx => (end - start).distance;

  Offset get midpoint => Offset((start.dx + end.dx) / 2, (start.dy + end.dy) / 2);

  double lengthCm(double pxPerCm) => pxPerCm > 0 ? lengthPx / pxPerCm : 0;

  MeasurementLine copyWith({
    String? id,
    Offset? start,
    Offset? end,
  }) {
    return MeasurementLine(
      id: id ?? this.id,
      start: start ?? this.start,
      end: end ?? this.end,
    );
  }
}

/// Output of local on-device perspective rectification.
@immutable
class RectifiedImageData {
  const RectifiedImageData({
    required this.image,
    required this.width,
    required this.height,
    required this.pxPerCm,
    required this.a4RectPx,
  });

  final ui.Image image;
  final int width;
  final int height;

  /// Uniform pixel density across the rectified garment plane.
  final double pxPerCm;

  /// Exact axis-aligned rectangle of the A4 reference sheet on the rectified image.
  final Rect a4RectPx;
}

/// Immutable UI state of the garment scanner prototype.
@immutable
class ScannerState {
  const ScannerState({
    this.step = ScannerStep.photo,
    this.originalImage,
    this.originalRgba,
    this.corners = const [],
    this.orientation = A4Orientation.portrait,
    this.isLoadingPhoto = false,
    this.isRectifying = false,
    this.isExporting = false,
    this.rectified,
    this.lines = const [],
    this.activeLineId,
    this.exportedPng,
    this.errorMessage,
  });

  final ScannerStep step;
  final ui.Image? originalImage;
  final Uint8List? originalRgba;

  /// Four A4 corner coordinates in [originalImage] pixel space.
  final List<Offset> corners;
  final A4Orientation orientation;

  final bool isLoadingPhoto;
  final bool isRectifying;
  final bool isExporting;

  final RectifiedImageData? rectified;
  final List<MeasurementLine> lines;
  final String? activeLineId;
  final Uint8List? exportedPng;
  final String? errorMessage;

  static const _sentinel = Object();

  ScannerState copyWith({
    ScannerStep? step,
    Object? originalImage = _sentinel,
    Object? originalRgba = _sentinel,
    List<Offset>? corners,
    A4Orientation? orientation,
    bool? isLoadingPhoto,
    bool? isRectifying,
    bool? isExporting,
    Object? rectified = _sentinel,
    List<MeasurementLine>? lines,
    Object? activeLineId = _sentinel,
    Object? exportedPng = _sentinel,
    Object? errorMessage = _sentinel,
  }) {
    return ScannerState(
      step: step ?? this.step,
      originalImage: identical(originalImage, _sentinel)
          ? this.originalImage
          : originalImage as ui.Image?,
      originalRgba: identical(originalRgba, _sentinel)
          ? this.originalRgba
          : originalRgba as Uint8List?,
      corners: corners ?? this.corners,
      orientation: orientation ?? this.orientation,
      isLoadingPhoto: isLoadingPhoto ?? this.isLoadingPhoto,
      isRectifying: isRectifying ?? this.isRectifying,
      isExporting: isExporting ?? this.isExporting,
      rectified: identical(rectified, _sentinel)
          ? this.rectified
          : rectified as RectifiedImageData?,
      lines: lines ?? this.lines,
      activeLineId: identical(activeLineId, _sentinel)
          ? this.activeLineId
          : activeLineId as String?,
      exportedPng: identical(exportedPng, _sentinel)
          ? this.exportedPng
          : exportedPng as Uint8List?,
      errorMessage: identical(errorMessage, _sentinel)
          ? this.errorMessage
          : errorMessage as String?,
    );
  }
}
