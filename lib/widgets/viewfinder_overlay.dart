import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/leafcheck_theme.dart';

/// Custom viewfinder overlay with a dark translucent mask outside the centered
/// 1:1 square guide box, corner brackets, and an optional tap-to-focus reticle.
class ViewfinderOverlay extends StatelessWidget {
  const ViewfinderOverlay({
    super.key,
    this.guideFraction = 0.74,
    this.focusPoint,
  });

  /// Fraction of the shortest available dimension used for the square guide.
  final double guideFraction;

  /// Screen-local tap point to display a brief focus ring.
  final Offset? focusPoint;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _ViewfinderPainter(guideFraction: guideFraction),
          ),
          if (focusPoint != null)
            Positioned(
              left: focusPoint!.dx - 28,
              top: focusPoint!.dy - 28,
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: LeafCheckColors.mintHighlight,
                    width: 2,
                  ),
                  color: LeafCheckColors.mintHighlight.withValues(alpha: 0.14),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ViewfinderPainter extends CustomPainter {
  const _ViewfinderPainter({required this.guideFraction});

  final double guideFraction;

  @override
  void paint(Canvas canvas, Size size) {
    final guideSide = math.min(size.width, size.height) * guideFraction;
    final left = (size.width - guideSide) / 2;
    final top = (size.height - guideSide) / 2;
    final guideRect = Rect.fromLTWH(left, top, guideSide, guideSide);
    const cornerRadius = 20.0;

    final outerPath = Path()..addRect(Offset.zero & size);
    final innerPath = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          guideRect,
          const Radius.circular(cornerRadius),
        ),
      );

    final maskPath = Path.combine(
      PathOperation.difference,
      outerPath,
      innerPath,
    );

    final maskPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.52)
      ..style = PaintingStyle.fill;
    canvas.drawPath(maskPath, maskPaint);

    // Subtle hairline guide border.
    final borderPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        guideRect,
        const Radius.circular(cornerRadius),
      ),
      borderPaint,
    );

    // Corner brackets.
    final bracketPaint = Paint()
      ..color = LeafCheckColors.mintHighlight
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round;

    const bracketLen = 28.0;
    final right = guideRect.right;
    final bottom = guideRect.bottom;

    // Top-left bracket.
    canvas.drawPath(
      Path()
        ..moveTo(left, top + bracketLen)
        ..lineTo(left, top + cornerRadius)
        ..arcToPoint(
          Offset(left + cornerRadius, top),
          radius: const Radius.circular(cornerRadius),
        )
        ..lineTo(left + bracketLen, top),
      bracketPaint,
    );

    // Top-right bracket.
    canvas.drawPath(
      Path()
        ..moveTo(right - bracketLen, top)
        ..lineTo(right - cornerRadius, top)
        ..arcToPoint(
          Offset(right, top + cornerRadius),
          radius: const Radius.circular(cornerRadius),
        )
        ..lineTo(right, top + bracketLen),
      bracketPaint,
    );

    // Bottom-left bracket.
    canvas.drawPath(
      Path()
        ..moveTo(left, bottom - bracketLen)
        ..lineTo(left, bottom - cornerRadius)
        ..arcToPoint(
          Offset(left + cornerRadius, bottom),
          radius: const Radius.circular(cornerRadius),
        )
        ..lineTo(left + bracketLen, bottom),
      bracketPaint,
    );

    // Bottom-right bracket.
    canvas.drawPath(
      Path()
        ..moveTo(right - bracketLen, bottom)
        ..lineTo(right - cornerRadius, bottom)
        ..arcToPoint(
          Offset(right, bottom - cornerRadius),
          radius: const Radius.circular(cornerRadius),
        )
        ..lineTo(right, bottom - bracketLen),
      bracketPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ViewfinderPainter oldDelegate) {
    return oldDelegate.guideFraction != guideFraction;
  }
}
