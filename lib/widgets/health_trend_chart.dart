import 'package:flutter/material.dart';

class HealthTrendChart extends StatelessWidget {
  final List<double> dataPoints; // Values between 0 and 100
  final Color color;

  const HealthTrendChart({
    super.key,
    required this.dataPoints,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    if (dataPoints.isEmpty) return const SizedBox();

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 1500),
      curve: Curves.easeInOutCubic,
      builder: (context, progress, child) {
        return LayoutBuilder(
          builder: (context, constraints) {
            return CustomPaint(
              size: Size(constraints.maxWidth, 120),
              painter: _ChartPainter(
                dataPoints: dataPoints,
                lineColor: color,
                progress: progress,
              ),
            );
          },
        );
      },
    );
  }
}

class _ChartPainter extends CustomPainter {
  final List<double> dataPoints;
  final Color lineColor;
  final double progress;

  _ChartPainter({
    required this.dataPoints,
    required this.lineColor,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (dataPoints.isEmpty) return;

    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 4.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final gradientPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withOpacity(0.3),
          lineColor.withOpacity(0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;

    final path = Path();
    final stepX = size.width / (dataPoints.length - 1);
    
    // Calculate Y coordinates mapping 0-100 to height (inverted)
    double getY(double value) => size.height - ((value / 100) * size.height);

    // Initial point
    path.moveTo(0, getY(dataPoints[0]));

    // Draw bezier curves
    for (int i = 0; i < dataPoints.length - 1; i++) {
      final x0 = i * stepX;
      final y0 = getY(dataPoints[i]);
      final x1 = (i + 1) * stepX;
      final y1 = getY(dataPoints[i + 1]);

      final controlX = x0 + (stepX / 2);
      
      path.cubicTo(
        controlX, y0,
        controlX, y1,
        x1, y1,
      );
    }

    // Path metrics for drawing animation progress
    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return;
    
    final metric = metrics.first;
    final drawLength = metric.length * progress;
    final drawPath = metric.extractPath(0, drawLength);

    // Draw the gradient fill under the animated path
    if (progress > 0) {
      final fillPath = Path.from(drawPath);
      // Close the path to fill
      final currentPoint = metric.getTangentForOffset(drawLength)?.position ?? Offset(size.width, getY(dataPoints.last));
      fillPath.lineTo(currentPoint.dx, size.height);
      fillPath.lineTo(0, size.height);
      fillPath.close();
      canvas.drawPath(fillPath, gradientPaint);
    }

    // Draw the stroke
    canvas.drawPath(drawPath, paint);

    // Draw data point circles for the revealed portion
    final pointPaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.fill;
      
    final whitePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    for (int i = 0; i < dataPoints.length; i++) {
      final pointX = i * stepX;
      // Only draw points that are revealed by the animation progress
      if (pointX <= size.width * progress) {
        final pointY = getY(dataPoints[i]);
        canvas.drawCircle(Offset(pointX, pointY), 6.0, pointPaint);
        canvas.drawCircle(Offset(pointX, pointY), 3.0, whitePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ChartPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.dataPoints != dataPoints;
  }
}
