import 'package:flutter/material.dart';
import 'theme.dart';

/// Opens [imageUrl] full screen: pinch or double-tap to zoom, drag to pan,
/// swipe down (when not zoomed) or tap ✕ to close. [heroTag] lets the image
/// fly in from where it was shown.
Future<void> showImageLightbox(
  BuildContext context, {
  required String imageUrl,
  required Object heroTag,
  String? caption,
}) => Navigator.of(context).push(
  PageRouteBuilder<void>(
    opaque: false,
    barrierColor: Colors.black,
    transitionDuration: Motion.of(context, Motion.medium),
    reverseTransitionDuration: Motion.of(context, Motion.fast),
    pageBuilder: (_, _, _) =>
        ImageLightbox(imageUrl: imageUrl, heroTag: heroTag, caption: caption),
    transitionsBuilder: (_, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  ),
);

class ImageLightbox extends StatefulWidget {
  final String imageUrl;
  final Object heroTag;
  final String? caption;
  const ImageLightbox({
    super.key,
    required this.imageUrl,
    required this.heroTag,
    this.caption,
  });

  @override
  State<ImageLightbox> createState() => _ImageLightboxState();
}

class _ImageLightboxState extends State<ImageLightbox>
    with SingleTickerProviderStateMixin {
  static const _doubleTapScale = 2.5;
  static const _dismissDistance = 120.0;

  final _transform = TransformationController();
  late final _zoomAnim = AnimationController(
    vsync: this,
    duration: Motion.medium,
  );
  Animation<Matrix4>? _zoomTween;
  TapDownDetails? _doubleTapAt;
  double _dragY = 0;

  bool get _zoomed => _transform.value.getMaxScaleOnAxis() > 1.01;

  @override
  void initState() {
    super.initState();
    _zoomAnim.addListener(() {
      if (_zoomTween != null) _transform.value = _zoomTween!.value;
    });
  }

  @override
  void dispose() {
    _zoomAnim.dispose();
    _transform.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    final Matrix4 target;
    if (_zoomed) {
      target = Matrix4.identity();
    } else {
      final p = _doubleTapAt?.localPosition ?? Offset.zero;
      // Zoom in around the tapped point.
      target = Matrix4.identity()
        ..translateByDouble(
          -p.dx * (_doubleTapScale - 1),
          -p.dy * (_doubleTapScale - 1),
          0,
          1,
        )
        ..scaleByDouble(_doubleTapScale, _doubleTapScale, 1, 1);
    }
    _zoomTween = Matrix4Tween(
      begin: _transform.value,
      end: target,
    ).animate(CurveTween(curve: Motion.curve).animate(_zoomAnim));
    _zoomAnim.duration = Motion.of(context, Motion.medium);
    _zoomAnim.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_dragY.abs() / (_dismissDistance * 2)).clamp(0.0, 1.0);
    return Scaffold(
      backgroundColor: Colors.black.withValues(alpha: 1 - progress),
      body: Stack(
        // Fill the screen; otherwise the stack shrinks to the top bar and
        // squeezes the image.
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: GestureDetector(
              onDoubleTapDown: (d) => _doubleTapAt = d,
              onDoubleTap: _toggleZoom,
              // Swipe down to close, only when not zoomed (otherwise the
              // drag pans the image).
              onVerticalDragUpdate: _zoomed
                  ? null
                  : (d) => setState(() => _dragY += d.delta.dy),
              onVerticalDragEnd: _zoomed
                  ? null
                  : (d) {
                      if (_dragY.abs() > _dismissDistance ||
                          (d.primaryVelocity ?? 0).abs() > 900) {
                        Navigator.pop(context);
                      } else {
                        setState(() => _dragY = 0);
                      }
                    },
              child: Transform.translate(
                offset: Offset(0, _dragY),
                child: InteractiveViewer(
                  transformationController: _transform,
                  minScale: 1,
                  maxScale: 5,
                  onInteractionEnd: (_) => setState(() {}),
                  child: Center(
                    child: Hero(
                      tag: widget.heroTag,
                      child: Image.network(
                        widget.imageUrl,
                        fit: BoxFit.contain,
                        loadingBuilder: (_, child, p) => p == null
                            ? child
                            : const Center(
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                ),
                              ),
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.broken_image_outlined,
                          color: Colors.white54,
                          size: 64,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    if (widget.caption != null)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(left: 12),
                          child: Text(
                            widget.caption!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      )
                    else
                      const Spacer(),
                    IconButton(
                      tooltip: 'Close',
                      color: Colors.white,
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.12),
                      ),
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!_zoomed && _dragY == 0)
            const Positioned(
              left: 0,
              right: 0,
              bottom: 24,
              child: SafeArea(
                child: Text(
                  'Pinch or double-tap to zoom · swipe down to close',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
