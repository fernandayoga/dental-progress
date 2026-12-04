import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';

/// Renders clinical framing guides tailored to dental photography categories,
/// with dedicated anatomical dental arch frames for Upper and Lower Occlusal.
class DentalFrameOverlay extends StatelessWidget {
  final String category;
  final bool showLabels;
  final bool dimOutside;

  const DentalFrameOverlay({
    super.key,
    required this.category,
    this.showLabels = true,
    this.dimOutside = true,
  });

  bool get isOcclusal =>
      category == 'Upper Occlusal' || category == 'Lower Occlusal';

  String get _guideTitle {
    switch (category) {
      case 'Upper Occlusal':
        return 'FRAME OCCLUSAL ATAS (RAHANG ATAS)';
      case 'Lower Occlusal':
        return 'FRAME OCCLUSAL BAWAH (RAHANG BAWAH)';
      case 'PasFoto':
        return 'FRAME PASFOTO 3:4';
      case 'Frontal Smile':
        return 'FRAME FRONTAL SMILE';
      case 'Right Lateral':
      case 'Left Lateral':
        return 'FRAME LATERAL OKLUSI';
      default:
        return 'CLINICAL ALIGNMENT GUIDE';
    }
  }

  String get _guideHint {
    switch (category) {
      case 'Upper Occlusal':
        return 'Posisikan lengkung gigi rahang atas tepat di dalam garis lengkung & garis tengah';
      case 'Lower Occlusal':
        return 'Posisikan lengkung gigi rahang bawah tepat di dalam garis lengkung & garis tengah';
      case 'PasFoto':
        return 'Posisikan wajah & bahu lurus di dalam bingkai oval 3:4';
      case 'Frontal Smile':
        return 'Sejajarkan garis tengah gigi seri dengan garis vertikal';
      case 'Right Lateral':
      case 'Left Lateral':
        return 'Sejajarkan bidang oklusal gigi dengan garis horizontal';
      default:
        return 'Posisikan objek gigi di tengah area fokus';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (category == 'None') {
      return const SizedBox.shrink();
    }

    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _DentalFramePainter(
              category: category,
              dimOutside: dimOutside,
            ),
          ),
          if (showLabels)
            Positioned(
              left: 16,
              right: 16,
              bottom: 14,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isOcclusal
                          ? AppColors.primary.withValues(alpha: 0.9)
                          : Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      _guideTitle,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _guideHint,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _DentalFramePainter extends CustomPainter {
  final String category;
  final bool dimOutside;

  _DentalFramePainter({
    required this.category,
    required this.dimOutside,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (category == 'Upper Occlusal' || category == 'Lower Occlusal') {
      _paintOcclusalArch(
        canvas,
        size,
        isUpper: category == 'Upper Occlusal',
      );
    } else if (category == 'PasFoto') {
      _paintPasFotoFrame(canvas, size);
    } else if (category == 'Frontal Smile') {
      _paintFrontalSmileFrame(canvas, size);
    } else if (category == 'Right Lateral' || category == 'Left Lateral') {
      _paintLateralFrame(canvas, size);
    } else {
      _paintGeneralGrid(canvas, size);
    }
  }

  void _paintOcclusalArch(Canvas canvas, Size size, {required bool isUpper}) {
    final center = Offset(size.width / 2, size.height / 2);
    final viewportWidth = (size.width * 0.84).clamp(160.0, size.height * 1.15);
    final viewportHeight = (size.height * 0.72).clamp(160.0, viewportWidth * 0.92);
    final mirrorRect = Rect.fromCenter(
      center: center,
      width: viewportWidth,
      height: viewportHeight,
    );

    if (dimOutside) {
      final outerPath = Path()
        ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
      final innerPath = Path()
        ..addRRect(
          RRect.fromRectAndRadius(mirrorRect, const Radius.circular(28)),
        );
      final maskPath = Path.combine(PathOperation.difference, outerPath, innerPath);
      canvas.drawPath(
        maskPath,
        Paint()..color = Colors.black.withValues(alpha: 0.45),
      );
    }

    // Outer occlusal mirror border
    final borderPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawRRect(
      RRect.fromRectAndRadius(mirrorRect, const Radius.circular(28)),
      borderPaint,
    );

    // Midline and transverse reference crosshairs
    final guidePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    _drawDashedLine(
      canvas,
      Offset(center.dx, mirrorRect.top + 10),
      Offset(center.dx, mirrorRect.bottom - 10),
      guidePaint,
    );
    _drawDashedLine(
      canvas,
      Offset(mirrorRect.left + 12, center.dy),
      Offset(mirrorRect.right - 12, center.dy),
      guidePaint,
    );

    // Anatomical Dental Arch Path (Horseshoe / U-shape)
    final archWidth = mirrorRect.width * 0.74;
    final archHeight = mirrorRect.height * 0.72;
    final archLeft = center.dx - archWidth / 2;
    final archRight = center.dx + archWidth / 2;
    final archTop = center.dy - archHeight / 2;
    final archBottom = center.dy + archHeight / 2;

    final outerArch = Path();
    final innerArch = Path();

    if (isUpper) {
      // Maxillary Arch: rounded anterior incisors at top, molars widening toward bottom
      outerArch.moveTo(archLeft + archWidth * 0.04, archBottom);
      outerArch.cubicTo(
        archLeft - archWidth * 0.02,
        archTop + archHeight * 0.42,
        archLeft + archWidth * 0.16,
        archTop,
        center.dx,
        archTop,
      );
      outerArch.cubicTo(
        archRight - archWidth * 0.16,
        archTop,
        archRight + archWidth * 0.02,
        archTop + archHeight * 0.42,
        archRight - archWidth * 0.04,
        archBottom,
      );

      // Inner palatal arch contour
      final insetX = archWidth * 0.22;
      final insetTop = archHeight * 0.22;
      innerArch.moveTo(archLeft + insetX, archBottom - archHeight * 0.04);
      innerArch.cubicTo(
        archLeft + insetX * 0.85,
        archTop + insetTop + archHeight * 0.32,
        archLeft + insetX * 1.45,
        archTop + insetTop,
        center.dx,
        archTop + insetTop,
      );
      innerArch.cubicTo(
        archRight - insetX * 1.45,
        archTop + insetTop,
        archRight - insetX * 0.85,
        archTop + insetTop + archHeight * 0.32,
        archRight - insetX,
        archBottom - archHeight * 0.04,
      );
    } else {
      // Mandibular Arch: rounded anterior incisors at bottom, molars extending upward
      outerArch.moveTo(archLeft + archWidth * 0.05, archTop);
      outerArch.cubicTo(
        archLeft - archWidth * 0.01,
        archBottom - archHeight * 0.42,
        archLeft + archWidth * 0.17,
        archBottom,
        center.dx,
        archBottom,
      );
      outerArch.cubicTo(
        archRight - archWidth * 0.17,
        archBottom,
        archRight + archWidth * 0.01,
        archBottom - archHeight * 0.42,
        archRight - archWidth * 0.05,
        archTop,
      );

      // Inner lingual arch contour
      final insetX = archWidth * 0.22;
      final insetBottom = archHeight * 0.22;
      innerArch.moveTo(archLeft + insetX, archTop + archHeight * 0.04);
      innerArch.cubicTo(
        archLeft + insetX * 0.85,
        archBottom - insetBottom - archHeight * 0.32,
        archLeft + insetX * 1.45,
        archBottom - insetBottom,
        center.dx,
        archBottom - insetBottom,
      );
      innerArch.cubicTo(
        archRight - insetX * 1.45,
        archBottom - insetBottom,
        archRight - insetX * 0.85,
        archBottom - insetBottom - archHeight * 0.32,
        archRight - insetX,
        archTop + archHeight * 0.04,
      );
    }

    // Glow shadow under arch for visibility on bright teeth / mucosa
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(outerArch, shadowPaint);

    // Primary clinical teal arch line
    final archPaint = Paint()
      ..color = const Color(0xFF2DD4BF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(outerArch, archPaint);

    final innerArchPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    _drawDashedPath(canvas, innerArch, innerArchPaint);

    // Draw individual tooth segment markers along the arch for alignment precision
    _drawToothMarkersAlongPath(canvas, outerArch, innerArch);

    // Anterior central incisor midpoint indicator
    final anteriorPoint = Offset(
      center.dx,
      isUpper ? archTop : archBottom,
    );
    canvas.drawCircle(
      anteriorPoint,
      4.5,
      Paint()..color = const Color(0xFF2DD4BF),
    );
    canvas.drawCircle(
      anteriorPoint,
      4.5,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  void _drawToothMarkersAlongPath(
    Canvas canvas,
    Path outerArch,
    Path innerArch,
  ) {
    final outerMetrics = outerArch.computeMetrics().toList();
    final innerMetrics = innerArch.computeMetrics().toList();
    if (outerMetrics.isEmpty || innerMetrics.isEmpty) return;

    final outerMetric = outerMetrics.first;
    final innerMetric = innerMetrics.first;

    final markerPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    // 13 dividers represent ~14 tooth slots from left molar to right molar
    const divisions = 14;
    for (int i = 1; i < divisions; i++) {
      final t = i / divisions;
      final pOuter = outerMetric.getTangentForOffset(outerMetric.length * t)?.position;
      final pInner = innerMetric.getTangentForOffset(innerMetric.length * t)?.position;
      if (pOuter != null && pInner != null) {
        canvas.drawLine(pOuter, pInner, markerPaint);
      }
    }
  }

  void _paintPasFotoFrame(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final frameHeight = size.height * 0.74;
    final frameWidth = (frameHeight * 0.75).clamp(140.0, size.width * 0.85);
    final rect = Rect.fromCenter(
      center: center,
      width: frameWidth,
      height: frameHeight,
    );

    if (dimOutside) {
      final outer = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
      final inner = Path()
        ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(12)));
      canvas.drawPath(
        Path.combine(PathOperation.difference, outer, inner),
        Paint()..color = Colors.black.withValues(alpha: 0.45),
      );
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(12)),
      Paint()
        ..color = const Color(0xFF2DD4BF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Head oval guide
    final headRect = Rect.fromCenter(
      center: Offset(center.dx, rect.top + rect.height * 0.36),
      width: rect.width * 0.48,
      height: rect.height * 0.44,
    );
    _drawDashedPath(
      canvas,
      Path()..addOval(headRect),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Eye level & midline
    final guidePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    _drawDashedLine(
      canvas,
      Offset(center.dx, rect.top + 8),
      Offset(center.dx, rect.bottom - 8),
      guidePaint,
    );
    _drawDashedLine(
      canvas,
      Offset(rect.left + 8, headRect.center.dy),
      Offset(rect.right - 8, headRect.center.dy),
      guidePaint,
    );
  }

  void _paintFrontalSmileFrame(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final rect = Rect.fromCenter(
      center: center,
      width: size.width * 0.84,
      height: size.height * 0.56,
    );

    if (dimOutside) {
      final outer = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
      final inner = Path()
        ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(20)));
      canvas.drawPath(
        Path.combine(PathOperation.difference, outer, inner),
        Paint()..color = Colors.black.withValues(alpha: 0.4),
      );
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(20)),
      Paint()
        ..color = const Color(0xFF2DD4BF).withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    final guidePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    _drawDashedLine(
      canvas,
      Offset(center.dx, rect.top + 10),
      Offset(center.dx, rect.bottom - 10),
      guidePaint,
    );
    _drawDashedLine(
      canvas,
      Offset(rect.left + 10, center.dy),
      Offset(rect.right - 10, center.dy),
      guidePaint,
    );
  }

  void _paintLateralFrame(Canvas canvas, Size size) {
    _paintFrontalSmileFrame(canvas, size);
  }

  void _paintGeneralGrid(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawLine(
      Offset(size.width / 3, 0),
      Offset(size.width / 3, size.height),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * 2 / 3, 0),
      Offset(size.width * 2 / 3, size.height),
      paint,
    );
    canvas.drawLine(
      Offset(0, size.height / 3),
      Offset(size.width, size.height / 3),
      paint,
    );
    canvas.drawLine(
      Offset(0, size.height * 2 / 3),
      Offset(size.width, size.height * 2 / 3),
      paint,
    );
  }

  void _drawDashedLine(Canvas canvas, Offset p1, Offset p2, Paint paint) {
    final path = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy);
    _drawDashedPath(canvas, path, paint);
  }

  void _drawDashedPath(Canvas canvas, Path path, Paint paint) {
    const dashLength = 6.0;
    const gapLength = 5.0;
    for (final metric in path.computeMetrics()) {
      double distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + dashLength).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashLength + gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DentalFramePainter oldDelegate) {
    return oldDelegate.category != category ||
        oldDelegate.dimOutside != dimOutside;
  }
}

