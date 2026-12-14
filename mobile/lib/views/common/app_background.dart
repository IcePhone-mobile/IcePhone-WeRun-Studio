import 'package:flutter/material.dart';

/// 全局统一背景包装组件
/// 以哈尔滨工业大学 (HIT) 校徽与校名素材作为学术优雅背景水印
// HIT watermark background wrapper with proportional scaling
class AppBackground extends StatelessWidget {
  final Widget child;
  final double opacity;
  final Alignment alignment;
  final BoxFit fit;
  final double scaleFactor;
  final EdgeInsetsGeometry? margin;

  const AppBackground({
    super.key,
    required this.child,
    this.opacity = 0.20,
    this.alignment = Alignment.center, // 上下左右完全居中
    this.fit = BoxFit.contain,
    this.scaleFactor = 0.50, // 等比例缩小至 50%
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        // 1. 底层学术雅致基色
        Positioned.fill(
          child: Container(
            color: theme.colorScheme.surfaceContainerLowest,
          ),
        ),
        // 2. 哈工大 HIT 校徽校名素材背景水印 (等比例缩小 50%，上下左右完全居中展现)
        Positioned.fill(
          child: Align(
            alignment: alignment,
            child: Container(
              margin: margin,
              child: FractionallySizedBox(
                widthFactor: scaleFactor,
                child: Opacity(
                  opacity: opacity,
                  child: Image.asset(
                    'assets/images/hit_bg.png',
                    fit: fit,
                    alignment: alignment,
                    errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
        ),
        // 3. 页面内容层
        Positioned.fill(
          child: child,
        ),
      ],
    );
  }
}

