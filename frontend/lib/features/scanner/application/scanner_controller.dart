import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/scanner_models.dart';
import 'homography_solver.dart';
import 'perspective_rectifier.dart';
import 'scanner_image_exporter.dart';

/// Auto-disposed controller managing the 4-step garment scanner prototype flow
/// and GPU `ui.Image` lifecycle.
final scannerControllerProvider =
    NotifierProvider.autoDispose<ScannerController, ScannerState>(
      ScannerController.new,
    );

class ScannerController extends Notifier<ScannerState> {
  bool _orientationPinnedByUser = false;
  int _lineCounter = 0;
  ui.Image? _ownedOriginalImage;
  ui.Image? _ownedRectifiedImage;

  @override
  ScannerState build() {
    ref.onDispose(_disposeOwnedImages);
    return const ScannerState();
  }

  void _disposeOwnedImages() {
    _ownedOriginalImage?.dispose();
    _ownedOriginalImage = null;
    _ownedRectifiedImage?.dispose();
    _ownedRectifiedImage = null;
  }

  /// Decodes selected image bytes, initializes default A4 corners, and moves
  /// to the calibration step.
  Future<void> loadPhotoBytes(Uint8List bytes) async {
    state = state.copyWith(isLoadingPhoto: true, errorMessage: null);
    try {
      final decoded = await decodePhotoForScanner(bytes);
      final oldOriginal = _ownedOriginalImage;
      final oldRectified = _ownedRectifiedImage;
      _ownedOriginalImage = decoded.image;
      _ownedRectifiedImage = null;

      final w = decoded.image.width.toDouble();
      final h = decoded.image.height.toDouble();

      // Default A4 quad centered in the frame with A4-like proportions.
      final quadH = h * 0.34;
      final quadW = (quadH * (21.0 / 29.7)).clamp(w * 0.16, w * 0.55);
      final left = (w - quadW) / 2;
      final top = (h - quadH) / 2;

      final initialCorners = <Offset>[
        Offset(left, top),
        Offset(left + quadW, top),
        Offset(left + quadW, top + quadH),
        Offset(left, top + quadH),
      ];

      _orientationPinnedByUser = false;

      state = ScannerState(
        step: ScannerStep.calibrate,
        originalImage: decoded.image,
        originalRgba: decoded.rgbaBytes,
        corners: initialCorners,
        orientation: QuadGeometry.detectA4Orientation(initialCorners),
      );

      oldOriginal?.dispose();
      oldRectified?.dispose();
    } catch (e) {
      state = state.copyWith(
        isLoadingPhoto: false,
        errorMessage: 'Nie udało się wczytać zdjęcia: $e',
      );
    }
  }

  /// Moves one of the 4 A4 reference corners in original image pixel coordinates.
  void updateCorner(int index, Offset imagePosition) {
    final image = state.originalImage;
    if (image == null || index < 0 || index >= state.corners.length) return;

    final clamped = Offset(
      imagePosition.dx.clamp(0.0, image.width.toDouble()),
      imagePosition.dy.clamp(0.0, image.height.toDouble()),
    );
    final updated = List<Offset>.of(state.corners);
    updated[index] = clamped;

    final nextOrientation = _orientationPinnedByUser
        ? state.orientation
        : QuadGeometry.detectA4Orientation(updated);

    state = state.copyWith(
      corners: updated,
      orientation: nextOrientation,
      errorMessage: null,
    );
  }

  /// Explicitly overrides A4 sheet orientation (portrait vs landscape).
  void setOrientation(A4Orientation orientation) {
    _orientationPinnedByUser = true;
    state = state.copyWith(orientation: orientation, errorMessage: null);
  }

  /// Computes homography and rectifies the photo locally in an isolate, then
  /// advances to the measurement step.
  Future<void> rectifyAndContinue() async {
    final original = state.originalImage;
    final rgba = state.originalRgba;
    if (original == null || rgba == null) return;

    state = state.copyWith(isRectifying: true, errorMessage: null);
    try {
      final rectified = await rectifyPhotoLocally(
        srcRgba: rgba,
        srcWidth: original.width,
        srcHeight: original.height,
        corners: state.corners,
        orientation: state.orientation,
      );

      final oldRectified = _ownedRectifiedImage;
      _ownedRectifiedImage = rectified.image;

      // Clamp any existing measurement lines into the new rectified image bounds.
      final clampedLines = [
        for (final line in state.lines)
          line.copyWith(
            start: Offset(
              line.start.dx.clamp(0.0, rectified.width.toDouble()),
              line.start.dy.clamp(0.0, rectified.height.toDouble()),
            ),
            end: Offset(
              line.end.dx.clamp(0.0, rectified.width.toDouble()),
              line.end.dy.clamp(0.0, rectified.height.toDouble()),
            ),
          ),
      ];

      state = state.copyWith(
        step: ScannerStep.measure,
        isRectifying: false,
        rectified: rectified,
        lines: clampedLines,
        exportedPng: null,
        errorMessage: null,
      );

      oldRectified?.dispose();
    } on RectificationException catch (e) {
      state = state.copyWith(isRectifying: false, errorMessage: e.message);
    } catch (e) {
      state = state.copyWith(
        isRectifying: false,
        errorMessage: 'Błąd podczas prostowania zdjęcia: $e',
      );
    }
  }

  /// Adds a new measurement line near [center] (or staggered near image center).
  void addMeasurementLine({Offset? center}) {
    final rectified = state.rectified;
    if (rectified == null) return;

    final w = rectified.width.toDouble();
    final h = rectified.height.toDouble();
    final halfSpan = (w * 0.18).clamp(36.0, w * 0.35);

    final staggerIndex = (state.lines.length % 5) - 2;
    final baseCenter =
        center ?? Offset(w * 0.5, (h * 0.5 + staggerIndex * h * 0.07).clamp(h * 0.15, h * 0.85));

    final start = Offset(
      (baseCenter.dx - halfSpan).clamp(16.0, w - 16.0),
      baseCenter.dy.clamp(16.0, h - 16.0),
    );
    final end = Offset(
      (baseCenter.dx + halfSpan).clamp(16.0, w - 16.0),
      baseCenter.dy.clamp(16.0, h - 16.0),
    );

    _lineCounter++;
    final newLine = MeasurementLine(
      id: 'm_$_lineCounter',
      start: start,
      end: end,
    );

    state = state.copyWith(
      lines: [...state.lines, newLine],
      activeLineId: newLine.id,
      exportedPng: null,
      errorMessage: null,
    );
  }

  /// Moves either the start or end handle of a measurement line.
  void updateLineEndpoint({
    required String lineId,
    required bool isStart,
    required Offset imagePosition,
  }) {
    final rectified = state.rectified;
    if (rectified == null) return;

    final clamped = Offset(
      imagePosition.dx.clamp(0.0, rectified.width.toDouble()),
      imagePosition.dy.clamp(0.0, rectified.height.toDouble()),
    );

    final updated = [
      for (final line in state.lines)
        if (line.id == lineId)
          isStart ? line.copyWith(start: clamped) : line.copyWith(end: clamped)
        else
          line,
    ];

    state = state.copyWith(
      lines: updated,
      activeLineId: lineId,
      exportedPng: null,
    );
  }

  void selectLine(String? lineId) {
    state = state.copyWith(activeLineId: lineId);
  }

  void removeLine(String lineId) {
    final remaining = [
      for (final line in state.lines)
        if (line.id != lineId) line,
    ];
    final nextActive = state.activeLineId == lineId
        ? (remaining.isNotEmpty ? remaining.last.id : null)
        : state.activeLineId;
    state = state.copyWith(
      lines: remaining,
      activeLineId: nextActive,
      exportedPng: null,
    );
  }

  /// Bakes all measurement overlays into a high-resolution PNG and moves to export step.
  Future<void> renderExportAndContinue() async {
    final rectified = state.rectified;
    if (rectified == null) return;

    state = state.copyWith(isExporting: true, errorMessage: null);
    try {
      final pngBytes = await exportMeasuredImagePng(
        rectified: rectified,
        lines: state.lines,
      );
      state = state.copyWith(
        step: ScannerStep.export,
        isExporting: false,
        exportedPng: pngBytes,
      );
    } catch (e) {
      state = state.copyWith(
        isExporting: false,
        errorMessage: 'Nie udało się wyrenderować zdjęcia: $e',
      );
    }
  }

  /// Navigates between already unlocked steps.
  void goToStep(ScannerStep target) {
    if (state.isLoadingPhoto || state.isRectifying || state.isExporting) return;

    final canEnter = switch (target) {
      ScannerStep.photo => true,
      ScannerStep.calibrate => state.originalImage != null,
      ScannerStep.measure => state.rectified != null,
      ScannerStep.export => state.exportedPng != null,
    };

    if (!canEnter) return;
    state = state.copyWith(step: target, errorMessage: null);
  }

  void clearError() {
    state = state.copyWith(errorMessage: null);
  }
}
