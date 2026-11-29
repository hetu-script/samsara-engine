import 'package:flutter/foundation.dart';

import '../samsara.dart';

class BorderComponent extends GameComponent {
  late Paint borderPaint;

  late Rect _border;
  Rect get border => _border;
  final double borderWidth;
  late RRect _rBorder;
  RRect get roundBorder => _rBorder;
  final double borderRadius;
  late RRect _clipRRect;
  RRect get clipRRect => _clipRRect;

  Rect _bounds = Rect.zero;
  Rect get bounds => _bounds;

  BorderComponent({
    super.key,
    super.position,
    super.size,
    super.scale,
    super.angle,
    super.nativeAngle,
    super.anchor,
    super.priority,
    super.opacity,
    super.children,
    super.lightConfig,
    super.paint,
    super.updateWhenOffscreen,
    this.borderWidth = 1.0,
    this.borderRadius = 0.0,
    Paint? borderPaint,
    super.isVisible,
  }) {
    this.borderPaint = borderPaint ?? Paint()
      ..color = Colors.white.withAlpha(180)
      ..strokeWidth = 0.35
      ..style = PaintingStyle.stroke;
    setPaint('borderPaint', this.borderPaint);

    generateBorder();
    size.addListener(generateBorder);
  }

  @mustCallSuper
  void generateBorder() {
    _border = Rect.fromLTWH(0, 0, width, height);
    _rBorder =
        RRect.fromLTRBR(0, 0, width, height, Radius.circular(borderRadius));

    _clipRRect = RRect.fromLTRBR(
      0 - borderWidth,
      0 - borderWidth,
      width + borderWidth * 2,
      height + borderWidth * 2,
      Radius.circular(borderRadius),
    );

    final topLeft = absoluteTopLeft;
    _bounds = Rect.fromLTWH(
      topLeft.x,
      topLeft.y,
      width,
      height,
    );
  }

  // @override
  // void renderTree(Canvas canvas) {
  //   canvas.save();
  //   if (borderRadius > 0) {
  //     canvas.clipRRect(clipRRect);
  //   } else {
  //     canvas.clipRect(border);
  //   }

  //   canvas.restore();
  //   super.renderTree(canvas);
  // }
}
