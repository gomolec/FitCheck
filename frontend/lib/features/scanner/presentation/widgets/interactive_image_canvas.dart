import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/theme_context_extension.dart';
import 'magnifier_loupe.dart';

/// Coordinate mapping helper between raw [ui.Image] pixels and canvas viewport pixels.
class ImageViewportMapper {
  const ImageViewportMapper({
    required this.viewportSize,
    required this.imageSize,
    required this.baseScale,
    required this.baseOffset,
    required this.matrix,
  });

  factory ImageViewportMapper.compute({
    required Size viewportSize,
    required Size imageSize,
    required Matrix4 matrix,
  }) {
    final scaleX = viewportSize.width / imageSize.width;
    final scaleY = viewportSize.height / imageSize.height;
    final baseScale = math.min(scaleX, scaleY);
    final renderedW = imageSize.width * baseScale;
    final renderedH = imageSize.height * baseScale;
    final baseOffset = Offset(
      (viewportSize.width - renderedW) / 2,
      (viewportSize.height - renderedH) / 2,
    );
    return ImageViewportMapper(
      viewportSize: viewportSize,
      imageSize: imageSize,
      baseScale: baseScale,
      baseOffset: baseOffset,
      matrix: matrix,
    );
  }

  final Size viewportSize;
  final Size imageSize;
  final double baseScale;
  final Offset baseOffset;
  final Matrix4 matrix;

  double get currentZoom => matrix.getMaxScaleOnAxis();

  double get imageToViewportScale => baseScale * currentZoom;

  /// Converts an [imagePoint] (pixels of `ui.Image`) to viewport logical pixels.
  Offset imageToViewport(Offset imagePoint) {
    final childPoint = baseOffset + imagePoint * baseScale;
    return MatrixUtils.transformPoint(matrix, childPoint);
  }

  /// Converts a [viewportPoint] (logical pixels) to `ui.Image` pixels.
  Offset viewportToImage(Offset viewportPoint) {
    final inverse = Matrix4.inverted(matrix);
    final childPoint = MatrixUtils.transformPoint(inverse, viewportPoint);
    return (childPoint - baseOffset) / baseScale;
  }
}

/// Interactive handle descriptor positioned in [ui.Image] pixel space.
class CanvasHandle<T> {
  const CanvasHandle({required this.id, required this.imagePosition});

  final T id;
  final Offset imagePosition;
}

/// Reusable zoomable/pannable image canvas with conflict-free draggable handles
/// and a precision [MagnifierLoupe] while dragging.
class InteractiveImageCanvas<T> extends StatefulWidget {
  const InteractiveImageCanvas({
    super.key,
    required this.image,
    required this.handles,
    required this.onHandleMoved,
    required this.overlayPainterBuilder,
    this.onTapImage,
    this.handleHitRadius = 30.0,
    this.maxScale = 5.0,
  });

  final ui.Image image;
  final List<CanvasHandle<T>> handles;
  final void Function(T handleId, Offset newImagePos) onHandleMoved;
  final CustomPainter Function(ImageViewportMapper mapper, T? draggedHandle)
  overlayPainterBuilder;
  final void Function(Offset imagePos)? onTapImage;
  final double handleHitRadius;
  final double maxScale;

  @override
  State<InteractiveImageCanvas<T>> createState() =>
      _InteractiveImageCanvasState<T>();
}

class _InteractiveImageCanvasState<T> extends State<InteractiveImageCanvas<T>> {
  final TransformationController _transformController =
      TransformationController();

  final Set<int> _activePointers = {};
  int? _dragPointerId;
  T? _draggedHandle;
  Offset _dragGrabOffset = Offset.zero;
  Offset? _dragTouchViewport;
  Offset? _dragTargetImage;
  Matrix4? _lockedMatrix;

  int? _tapPointerId;
  Offset? _tapDownViewport;

  @override
  void initState() {
    super.initState();
    _transformController.addListener(_onTransformChanged);
  }

  @override
  void didUpdateWidget(covariant InteractiveImageCanvas<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image) {
      _resetTransform();
    }
  }

  @override
  void dispose() {
    _transformController.removeListener(_onTransformChanged);
    _transformController.dispose();
    super.dispose();
  }

  void _onTransformChanged() {
    // Prevent any background drift while a handle drag is in progress.
    if (_draggedHandle != null && _lockedMatrix != null) {
      if (_transformController.value != _lockedMatrix) {
        _transformController.value = Matrix4.copy(_lockedMatrix!);
      }
      return;
    }
    if (mounted) setState(() {});
  }

  void _resetTransform() {
    _lockedMatrix = null;
    _transformController.value = Matrix4.identity();
  }

  ImageViewportMapper _mapperFor(Size viewportSize) {
    return ImageViewportMapper.compute(
      viewportSize: viewportSize,
      imageSize: Size(
        widget.image.width.toDouble(),
        widget.image.height.toDouble(),
      ),
      matrix: _transformController.value,
    );
  }

  void _handlePointerDown(PointerDownEvent event, ImageViewportMapper mapper) {
    _activePointers.add(event.pointer);

    // Multi-touch always yields to pinch-to-zoom.
    if (_activePointers.length > 1) {
      if (_draggedHandle != null) {
        setState(() {
          _draggedHandle = null;
          _dragPointerId = null;
          _dragTouchViewport = null;
          _dragTargetImage = null;
          _lockedMatrix = null;
        });
      }
      _tapPointerId = null;
      _tapDownViewport = null;
      return;
    }

    // Hit-test nearest handle in viewport coordinates.
    CanvasHandle<T>? bestHandle;
    var bestDist = widget.handleHitRadius;
    Offset bestViewportPos = Offset.zero;

    for (final handle in widget.handles) {
      final vp = mapper.imageToViewport(handle.imagePosition);
      final dist = (vp - event.localPosition).distance;
      if (dist <= bestDist) {
        bestDist = dist;
        bestHandle = handle;
        bestViewportPos = vp;
      }
    }

    if (bestHandle != null) {
      setState(() {
        _draggedHandle = bestHandle!.id;
        _dragPointerId = event.pointer;
        _dragGrabOffset = bestViewportPos - event.localPosition;
        _dragTouchViewport = event.localPosition;
        _dragTargetImage = bestHandle.imagePosition;
        _lockedMatrix = Matrix4.copy(_transformController.value);
      });
      _tapPointerId = null;
      _tapDownViewport = null;
    } else {
      _tapPointerId = event.pointer;
      _tapDownViewport = event.localPosition;
    }
  }

  void _handlePointerMove(PointerMoveEvent event, ImageViewportMapper mapper) {
    if (_draggedHandle != null && event.pointer == _dragPointerId) {
      final desiredViewport = event.localPosition + _dragGrabOffset;
      final rawImagePos = mapper.viewportToImage(desiredViewport);
      final clampedImagePos = Offset(
        rawImagePos.dx.clamp(0.0, widget.image.width.toDouble()),
        rawImagePos.dy.clamp(0.0, widget.image.height.toDouble()),
      );

      widget.onHandleMoved(_draggedHandle as T, clampedImagePos);
      setState(() {
        _dragTouchViewport = event.localPosition;
        _dragTargetImage = clampedImagePos;
      });
      return;
    }

    if (event.pointer == _tapPointerId && _tapDownViewport != null) {
      if ((event.localPosition - _tapDownViewport!).distance > 10) {
        _tapPointerId = null;
        _tapDownViewport = null;
      }
    }
  }

  void _handlePointerUpOrCancel(
    PointerEvent event,
    ImageViewportMapper mapper, {
    required bool isUp,
  }) {
    _activePointers.remove(event.pointer);

    if (event.pointer == _dragPointerId) {
      setState(() {
        _draggedHandle = null;
        _dragPointerId = null;
        _dragTouchViewport = null;
        _dragTargetImage = null;
        _lockedMatrix = null;
      });
    }

    if (isUp && event.pointer == _tapPointerId && _tapDownViewport != null) {
      final imagePos = mapper.viewportToImage(event.localPosition);
      if (imagePos.dx >= 0 &&
          imagePos.dy >= 0 &&
          imagePos.dx <= widget.image.width &&
          imagePos.dy <= widget.image.height) {
        widget.onTapImage?.call(imagePos);
      }
    }

    if (event.pointer == _tapPointerId) {
      _tapPointerId = null;
      _tapDownViewport = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportSize = constraints.biggest;
        if (viewportSize.isEmpty) return const SizedBox.shrink();

        final mapper = _mapperFor(viewportSize);
        final isZoomed = mapper.currentZoom > 1.05;

        return Stack(
          children: [
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (e) => _handlePointerDown(e, mapper),
                onPointerMove: (e) => _handlePointerMove(e, mapper),
                onPointerUp: (e) =>
                    _handlePointerUpOrCancel(e, mapper, isUp: true),
                onPointerCancel: (e) =>
                    _handlePointerUpOrCancel(e, mapper, isUp: false),
                child: ClipRect(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Container(color: context.colors.sunken),
                      ),
                      Positioned.fill(
                        child: InteractiveViewer(
                          transformationController: _transformController,
                          panEnabled: _draggedHandle == null,
                          scaleEnabled: _draggedHandle == null,
                          minScale: 1.0,
                          maxScale: widget.maxScale,
                          boundaryMargin: const EdgeInsets.all(80),
                          child: SizedBox(
                            width: viewportSize.width,
                            height: viewportSize.height,
                            child: RawImage(
                              image: widget.image,
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.medium,
                            ),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: widget.overlayPainterBuilder(
                              mapper,
                              _draggedHandle,
                            ),
                          ),
                        ),
                      ),
                      if (_draggedHandle != null &&
                          _dragTouchViewport != null &&
                          _dragTargetImage != null)
                        MagnifierLoupe(
                          image: widget.image,
                          targetImagePos: _dragTargetImage!,
                          touchViewportPos: _dragTouchViewport!,
                          viewportSize: viewportSize,
                          currentImageToViewportScale:
                              mapper.imageToViewportScale,
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (isZoomed)
              Positioned(
                right: 12,
                top: 12,
                child: GestureDetector(
                  onTap: _resetTransform,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    color: context.colors.ink.withValues(alpha: 0.85),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.zoom_out_map,
                          size: 15,
                          color: context.colors.inkInverse,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Resetuj zoom',
                          style: context.typo.small.copyWith(
                            color: context.colors.inkInverse,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
