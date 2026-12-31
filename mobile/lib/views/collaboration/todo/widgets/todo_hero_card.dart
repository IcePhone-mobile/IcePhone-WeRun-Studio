import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 复刻原型「我的待办」Hero 卡片：深靛蓝渐变背景、轨道装饰线条与双指标数字。
class TodoHeroCard extends StatelessWidget {
  const TodoHeroCard({
    super.key,
    required this.kicker,
    required this.title,
    required this.pendingCount,
    required this.todayCount,
  });

  final String kicker;
  final String title;
  final int pendingCount;
  final int todayCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final startColor = isDark
        ? colors.primaryContainer
        : Color.lerp(colors.primary, Colors.black, 0.28)!;
    final endColor = isDark
        ? Color.lerp(colors.primaryContainer, colors.surfaceContainer, 0.35)!
        : Color.lerp(colors.primary, colors.tertiary, 0.14)!;
    final onHero = isDark ? colors.onPrimaryContainer : colors.onPrimary;
    final subColor = onHero.withValues(alpha: 0.78);
    final lineColor = onHero.withValues(alpha: 0.24);

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        constraints: const BoxConstraints(minHeight: 128),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [startColor, endColor],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _OrbitArtPainter(lineColor)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(17, 15, 17, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(Icons.layers_outlined, size: 13, color: subColor),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          kicker,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: subColor,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: onHero,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _HeroStat(
                        value: pendingCount,
                        label: '待处理',
                        valueColor: onHero,
                        labelColor: subColor,
                      ),
                      Container(
                        width: 1,
                        height: 14,
                        margin: const EdgeInsets.symmetric(horizontal: 12),
                        color: onHero.withValues(alpha: 0.35),
                      ),
                      _HeroStat(
                        value: todayCount,
                        label: '今日相关',
                        valueColor: onHero,
                        labelColor: subColor,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.value,
    required this.label,
    required this.valueColor,
    required this.labelColor,
  });

  final int value;
  final String label;
  final Color valueColor;
  final Color labelColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          '$value',
          style: textTheme.titleLarge?.copyWith(
            color: valueColor,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
            height: 1,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(color: labelColor, fontSize: 12),
        ),
      ],
    );
  }
}

class _OrbitArtPainter extends CustomPainter {
  const _OrbitArtPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.80, size.height * 0.48);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-29 * math.pi / 180);

    stroke.color = color.withValues(alpha: 0.55);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 176, height: 76),
      stroke,
    );
    stroke.color = color.withValues(alpha: 0.35);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 142, height: 110),
      stroke,
    );
    stroke.color = color.withValues(alpha: 0.22);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 206, height: 102),
      stroke,
    );
    canvas.restore();

    stroke.color = color.withValues(alpha: 0.6);
    canvas.drawCircle(center, 18, stroke);
    stroke.color = color.withValues(alpha: 0.35);
    canvas.drawCircle(center, 10, stroke);

    final dot = Paint()..color = color.withValues(alpha: 0.72);
    canvas.drawCircle(center, 3, dot);
    canvas.drawCircle(Offset(size.width * 0.62, size.height * 0.70), 3.2, dot);
    canvas.drawCircle(Offset(size.width * 0.90, size.height * 0.25), 2.5, dot);
  }

  @override
  bool shouldRepaint(covariant _OrbitArtPainter oldDelegate) =>
      oldDelegate.color != color;
}
