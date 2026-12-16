import 'package:flutter/material.dart';
import 'package:frontier_trial/detection/detection.dart';

/// Shows a photo with a labelled box over each detection.
///
/// Boxes come in image pixels. The photo is fitted inside the available
/// space, so each box is scaled and offset to match.
class DetectionOverlay extends StatelessWidget {
  const DetectionOverlay({
    super.key,
    required this.image,
    required this.imageSize,
    this.detections = const [],
  });

  final ImageProvider image;
  final Size imageSize;
  final List<Detection> detections;

  /// Where a box in image pixels lands inside a [fitted] rectangle.
  static Rect mapBox(Rect box, Size imageSize, Rect fitted) {
    final scale = fitted.width / imageSize.width;
    return Rect.fromLTWH(
      fitted.left + box.left * scale,
      fitted.top + box.top * scale,
      box.width * scale,
      box.height * scale,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final outer = Offset.zero & constraints.biggest;
      final fittedSizes = applyBoxFit(BoxFit.contain, imageSize, outer.size);
      final fitted = Alignment.center.inscribe(fittedSizes.destination, outer);

      return Stack(
        children: [
          Positioned.fromRect(
            rect: fitted,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image(image: image, fit: BoxFit.fill),
            ),
          ),
          for (final (index, detection) in detections.indexed)
            _AnimatedBox(
              key: ValueKey('box-$index-${detection.box}'),
              rect: mapBox(detection.box, imageSize, fitted)
                  .intersect(fitted)
                  .deflate(2),
              detection: detection,
              delay: Duration(milliseconds: 120 * index),
            ),
        ],
      );
    });
  }
}

class _AnimatedBox extends StatefulWidget {
  const _AnimatedBox({
    super.key,
    required this.rect,
    required this.detection,
    required this.delay,
  });

  final Rect rect;
  final Detection detection;
  final Duration delay;

  @override
  State<_AnimatedBox> createState() => _AnimatedBoxState();
}

class _AnimatedBoxState extends State<_AnimatedBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final detection = widget.detection;
    final color = detection.isCow
        ? const Color(0xFF3DDC84)
        : Theme.of(context).colorScheme.tertiaryContainer;
    final percent = (detection.confidence * 100).round();

    return Positioned.fromRect(
      rect: widget.rect,
      child: FadeTransition(
        opacity: _controller,
        child: ScaleTransition(
          scale: Tween(begin: 1.08, end: 1.0).animate(
              CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic)),
          child: Semantics(
            label: '${detection.label}, $percent percent',
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: color.withValues(alpha: .08),
                border: Border.all(color: color, width: 3),
              ),
              alignment: Alignment.topLeft,
              child: Container(
                margin: const EdgeInsets.all(6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${detection.label} · $percent%',
                  style: const TextStyle(
                    color: Color(0xFF0C0E31),
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
