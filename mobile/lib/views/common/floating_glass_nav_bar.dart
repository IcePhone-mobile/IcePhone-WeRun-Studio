import 'dart:ui';
import 'package:flutter/material.dart';

/// 悬浮毛玻璃导航项数据模型
class FloatingGlassNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final Widget? badge;

  const FloatingGlassNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.badge,
  });
}

/// iOS 风格圆角悬浮透明毛玻璃底部导航栏
///
/// 特性：
/// 1. 采用 BackdropFilter + ImageFilter.blur 实现真实双向高斯模糊毛玻璃；
/// 2. ClipRRect 圆角包裹，杜绝模糊边缘溢出；
/// 3. 四周留白（上下左右均有 Margins），呈现悬浮物理景深；
/// 4. 细微半透明高光描边 (Specular Hairline Border) 与弥散式投影；
/// 5. 优雅触摸响应与未读徽标适配。
class FloatingGlassNavBar extends StatelessWidget {
  static const _defaultHeight = 64.0;
  static const _defaultVerticalMargin = 10.0;
  static const defaultContentClearance =
      _defaultHeight + _defaultVerticalMargin * 2;

  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<FloatingGlassNavItem> items;
  final EdgeInsetsGeometry margin;
  final double height;
  final double borderRadius;
  final double blurSigma;

  const FloatingGlassNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
    this.margin = const EdgeInsets.symmetric(
      horizontal: 20,
      vertical: _defaultVerticalMargin,
    ),
    this.height = _defaultHeight,
    this.borderRadius = 28,
    this.blurSigma = 20,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return SafeArea(
      top: false,
      bottom: true,
      child: Container(
        margin: margin,
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
              blurRadius: 24,
              offset: const Offset(0, 8),
              spreadRadius: -2,
            ),
            BoxShadow(
              color: theme.colorScheme.primary.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
            child: Container(
              decoration: BoxDecoration(
                // 高透明度毛玻璃底色，让底层内容与背景完全透出并经高斯模糊折射
                color: isDark
                    ? Colors.black.withValues(alpha: 0.35)
                    : Colors.white.withValues(alpha: 0.28),
                borderRadius: BorderRadius.circular(borderRadius),
                // 模拟光线在玻璃折射边缘的真实细微高光
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.15)
                      : Colors.white.withValues(alpha: 0.55),
                  width: 1.0,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (int i = 0; i < items.length; i++)
                    Expanded(
                      child: _buildNavItem(
                        context: context,
                        index: i,
                        item: items[i],
                        isSelected: i == currentIndex,
                        theme: theme,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required BuildContext context,
    required int index,
    required FloatingGlassNavItem item,
    required bool isSelected,
    required ThemeData theme,
  }) {
    final selectedColor = theme.colorScheme.primary;
    final unselectedColor = theme.colorScheme.secondary.withValues(alpha: 0.65);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => onTap(index),
        borderRadius: BorderRadius.circular(borderRadius),
        splashColor: selectedColor.withValues(alpha: 0.06),
        highlightColor: selectedColor.withValues(alpha: 0.04),
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.symmetric(
              horizontal: items.length > 4 ? 4 : 10,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              // 选中项拥有若隐若现的微弱浅色胶囊高光
              color: isSelected
                  ? selectedColor.withValues(alpha: 0.08)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      isSelected ? item.activeIcon : item.icon,
                      size: 22,
                      color: isSelected ? selectedColor : unselectedColor,
                    ),
                    if (item.badge != null)
                      Positioned(
                        right: -10,
                        top: -5,
                        child: item.badge!,
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Flexible(
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                      color: isSelected ? selectedColor : unselectedColor,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
