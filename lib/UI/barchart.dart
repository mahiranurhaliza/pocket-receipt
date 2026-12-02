import 'dart:math' as math;
import 'package:flutter/material.dart';

class BarChartDataData {
  final String label;
  final double value;
  final bool isThisMonth;
  final bool isSelected;

  const BarChartDataData({
    required this.label,
    required this.value,
    required this.isThisMonth,
    this.isSelected = false,
  });
}

class ResponsiveBarChart extends StatelessWidget {
  final List<BarChartDataData> items;
  final String title;
  final String totalExpense;
  final double maxValue;
  final ValueChanged<int>? onItemSelected;

  const ResponsiveBarChart({
    super.key,
    required this.items,
    this.title = 'This week expense',
    this.totalExpense = 'Rp231.000',
    this.maxValue = 440000,
    this.onItemSelected,
  });

  @override
  Widget build(BuildContext context) {
    final List<BarChartDataData> eightItems = items.length == 8
        ? items
        : List.generate(
            8,
            (i) => i < items.length
                ? items[i]
                : BarChartDataData(
                    label: 'W${i + 1}',
                    value: 0,
                    isThisMonth: i >= 4,
                    isSelected: i == 7,
                  ),
          );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F8F8),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF1E1E1E),
              fontSize: 15,
              fontFamily: 'Bricolage Grotesque',
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            totalExpense,
            style: const TextStyle(
              color: Color(0xFF1E1E1E),
              fontSize: 20,
              fontFamily: 'Bricolage Grotesque',
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),

          Container(
            height: 235,
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0x33FFF185),
              borderRadius: BorderRadius.circular(10),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                const double rightYAxisWidth = 46.0;
                final double chartWidth = (constraints.maxWidth - rightYAxisWidth)
                    .clamp(60.0, constraints.maxWidth);

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) {
                    if (onItemSelected == null || eightItems.isEmpty) return;
                    final dx = details.localPosition.dx;
                    if (dx >= 0 && dx <= chartWidth) {
                      final barAreaWidth = chartWidth / eightItems.length;
                      final index = (dx / barAreaWidth)
                          .floor()
                          .clamp(0, eightItems.length - 1);
                      onItemSelected!(index);
                    }
                  },
                  child: CustomPaint(
                    size: Size(constraints.maxWidth, constraints.maxHeight),
                    painter: _BarChartPainter(
                      items: eightItems,
                      fallbackMaxValue: maxValue,
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),

          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 16,
                height: 16,
                decoration: const BoxDecoration(
                  color: Color(0xB2D2BFEE),
                ),
              ),
              const SizedBox(width: 6),
              const Text(
                'Past month',
                style: TextStyle(
                  color: Color(0xFF1E1E1E),
                  fontSize: 13,
                  fontFamily: 'Bricolage Grotesque',
                  fontWeight: FontWeight.w400,
                ),
              ),
              const SizedBox(width: 24),
              Container(
                width: 16,
                height: 16,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFFFB870), Color(0xFFD2BFEE)],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const Text(
                'This month',
                style: TextStyle(
                  color: Color(0xFF1E1E1E),
                  fontSize: 13,
                  fontFamily: 'Bricolage Grotesque',
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BarChartPainter extends CustomPainter {
  final List<BarChartDataData> items;
  final double fallbackMaxValue;

  _BarChartPainter({
    required this.items,
    required this.fallbackMaxValue,
  });

  static String _formatCompact(double value) {
    if (value >= 1000000) {
      final jt = value / 1000000;
      return '${jt.toStringAsFixed(jt % 1 == 0 ? 0 : 1)}jt';
    }
    if (value >= 1000) {
      final rb = value / 1000;
      return '${rb.toStringAsFixed(rb % 1 == 0 ? 0 : 0)}k';
    }
    return value.toStringAsFixed(0);
  }

  @override
  void paint(Canvas canvas, Size size) {
    const double topPadding = 18.0;
    const double bottomPadding = 58.0;
    const double rightYAxisWidth = 46.0;

    final double chartHeight =
        (size.height - topPadding - bottomPadding).clamp(40.0, 400.0);
    final double chartWidth =
        (size.width - rightYAxisWidth).clamp(60.0, size.width);

    final values = items.map((e) => e.value).toList();
    final double rawMin =
        values.isEmpty ? 0.0 : values.reduce((a, b) => a < b ? a : b);
    final double rawMax =
        values.isEmpty ? fallbackMaxValue : values.reduce((a, b) => a > b ? a : b);

    final double minVal = rawMin < 0 ? 0.0 : rawMin;
    final double maxVal =
        rawMax > minVal ? rawMax : (rawMax > 0 ? rawMax : fallbackMaxValue);

    const int levelCount = 5;
    final double span = (maxVal - minVal) > 0 ? (maxVal - minVal) : maxVal;
    final double step = span > 0 ? span / levelCount : 0.0;

    final Paint dashPaint = Paint()
      ..color = const Color(0x7F1E1E1E)
      ..strokeWidth = 1.0;

    final TextPainter textPainter = TextPainter(
      textDirection: TextDirection.ltr,
    );

    for (int i = 0; i < levelCount; i++) {
      final int levelNumber = levelCount - i;
      final double levelValue = minVal + (step * levelNumber);

      final double levelRatio = (levelNumber - 1) / (levelCount - 1);
      final double y = topPadding + (chartHeight * (1.0 - levelRatio));

      _drawDashedLine(canvas, Offset(8, y), Offset(chartWidth - 6, y), dashPaint);

      textPainter.text = TextSpan(
        text: _formatCompact(levelValue),
        style: const TextStyle(
          color: Color(0xFF1E1E1E),
          fontSize: 11,
          fontFamily: 'Bricolage Grotesque',
          fontWeight: FontWeight.w500,
        ),
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(chartWidth + 4, y - (textPainter.height / 2)),
      );
    }

    if (items.isEmpty) return;

    final double barAreaWidth = chartWidth / items.length;
    final double barWidth = (barAreaWidth * 0.50).clamp(10.0, 24.0);
    final double bottomY = topPadding + chartHeight;

    for (int i = 0; i < items.length; i++) {
      final item = items[i];
      final double centerX = (i * barAreaWidth) + (barAreaWidth / 2);

      double barRatio;
      if (maxVal == minVal) {
        barRatio = maxVal > 0 ? 1.0 : 0.05;
      } else {
        barRatio = ((item.value - minVal) / (maxVal - minVal)).clamp(0.05, 1.0);
      }

      final double currentBarHeight = chartHeight * barRatio;
      final double barTop = bottomY - currentBarHeight;

      final Rect barRect = Rect.fromLTRB(
        centerX - (barWidth / 2),
        barTop,
        centerX + (barWidth / 2),
        bottomY,
      );

      final Paint barPaint = Paint();
      if (item.isThisMonth) {
        barPaint.shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFB870), Color(0xFFD2BFEE)],
        ).createShader(barRect);
      } else {
        barPaint.color = const Color(0xB2D2BFEE);
      }

      final RRect roundedBar = RRect.fromRectAndCorners(
        barRect,
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      );
      canvas.drawRRect(roundedBar, barPaint);

      if (item.isSelected) {
        final Paint highlightPaint = Paint()
          ..color = const Color(0xFF1E1E1E)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;
        canvas.drawRRect(roundedBar, highlightPaint);
      }

      textPainter.text = TextSpan(
        text: item.label,
        style: TextStyle(
          color: const Color(0xFF1E1E1E),
          fontSize: 10,
          fontFamily: 'Bricolage Grotesque',
          fontWeight: item.isSelected ? FontWeight.w700 : FontWeight.w500,
        ),
      );
      textPainter.layout();

      final double verticalTextHeight = textPainter.width;
      final double verticalTextWidth = textPainter.height;
      final double startY = bottomY + 6 + verticalTextHeight;

      canvas.save();
      canvas.translate(centerX - (verticalTextWidth / 2), startY);
      canvas.rotate(-math.pi / 2);
      textPainter.paint(canvas, Offset.zero);
      canvas.restore();

      if (item.isSelected) {
        final Paint underlinePaint = Paint()
          ..color = const Color(0xFF1E1E1E)
          ..strokeWidth = 1.5;

        final double underlineY = bottomY + 10 + verticalTextHeight;
        canvas.drawLine(
          Offset(centerX - 8, underlineY),
          Offset(centerX + 8, underlineY),
          underlinePaint,
        );
      }
    }
  }

  void _drawDashedLine(Canvas canvas, Offset start, Offset end, Paint paint) {
    const double dashWidth = 3.0;
    const double dashSpace = 3.0;
    double startX = start.dx;

    while (startX < end.dx) {
      canvas.drawLine(
        Offset(startX, start.dy),
        Offset((startX + dashWidth).clamp(start.dx, end.dx), start.dy),
        paint,
      );
      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) {
    return oldDelegate.items != items ||
        oldDelegate.fallbackMaxValue != fallbackMaxValue;
  }
}