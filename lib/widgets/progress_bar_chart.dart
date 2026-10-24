import 'package:flutter/material.dart';

class ProgressBarChart extends StatelessWidget {
  final List<double> data;
  final Color color;

  const ProgressBarChart({
    super.key,
    required this.data,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) return const SizedBox();

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 1200),
      curve: Curves.elasticOut,
      builder: (context, progress, child) {
        return LayoutBuilder(
          builder: (context, constraints) {
            return CustomPaint(
              size: Size(constraints.maxWidth, 200),
              painter: _BarChartPainter(
                data: data,
                color: color,
                progress: progress,
              ),
            );
          },
        );
      },
    );
  }
}

class _BarChartPainter extends CustomPainter {
  final List<double> data;
  final Color color;
  final double progress;
  final List<String> labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  _BarChartPainter({
    required this.data,
    required this.color,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final double maxVal = data.reduce((a, b) => a > b ? a : b).clamp(1.0, double.infinity);
    final double graphHeight = size.height - 24; // Leave room for text
    final double barWidth = (size.width / data.length) * 0.5;
    final double spacing = (size.width / data.length) * 0.5;
    
    final paint = Paint()..style = PaintingStyle.fill;
    final bgPaint = Paint()..color = color.withOpacity(0.1)..style = PaintingStyle.fill;

    for (int i = 0; i < data.length; i++) {
      final double x = (i * (barWidth + spacing)) + (spacing / 2);
      final double normalizedHeight = (data[i] / maxVal) * graphHeight;
      final double animatedHeight = normalizedHeight * progress;
      final double y = graphHeight - animatedHeight;

      // Draw background bar
      final bgRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, 0, barWidth, graphHeight),
        const Radius.circular(8),
      );
      canvas.drawRRect(bgRect, bgPaint);

      // Draw foreground animated bar
      final fgRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, barWidth, animatedHeight),
        const Radius.circular(8),
      );
      paint.color = (i == data.length - 1) ? color : color.withOpacity(0.5);
      canvas.drawRRect(fgRect, paint);

      // Draw text label
      final textPainter = TextPainter(
        text: TextSpan(
          text: labels[i % labels.length],
          style: const TextStyle(color: Colors.grey, fontSize: 12),
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      textPainter.paint(
        canvas, 
        Offset(x + (barWidth / 2) - (textPainter.width / 2), graphHeight + 8)
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.data != data;
  }
}
