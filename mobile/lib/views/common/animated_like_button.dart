import 'package:flutter/material.dart';

/// 具有微动效的 Twitter/Instagram 风格点赞按钮
/// 点击时触发心跳微弹跳缩放 (1.0 -> 1.35 -> 1.0) 动效，带来清脆的触感反馈
class AnimatedLikeButton extends StatefulWidget {
  final bool isLiked;
  final int count;
  final VoidCallback onTap;
  final double iconSize;
  final double fontSize;

  const AnimatedLikeButton({
    super.key,
    required this.isLiked,
    required this.count,
    required this.onTap,
    this.iconSize = 18,
    this.fontSize = 13,
  });

  @override
  State<AnimatedLikeButton> createState() => _AnimatedLikeButtonState();
}

class _AnimatedLikeButtonState extends State<AnimatedLikeButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.35)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.35, end: 1.0)
            .chain(CurveTween(curve: Curves.bounceOut)),
        weight: 50,
      ),
    ]).animate(_controller);
  }

  @override
  void didUpdateWidget(covariant AnimatedLikeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isLiked && widget.isLiked && !_controller.isAnimating) {
      _controller.forward(from: 0.0);
    } else if (oldWidget.isLiked && !widget.isLiked) {
      _controller.reset();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (!widget.isLiked) {
      _controller.forward(from: 0.0);
    }
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeColor = theme.colorScheme.error;
    final inactiveColor = theme.colorScheme.secondary.withValues(alpha: 0.8);

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: _handleTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ScaleTransition(
              scale: _scaleAnimation,
              child: Icon(
                widget.isLiked
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                size: widget.iconSize,
                color: widget.isLiked ? activeColor : inactiveColor,
              ),
            ),
            const SizedBox(width: 6),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                fontSize: widget.fontSize,
                fontWeight:
                    widget.isLiked ? FontWeight.w600 : FontWeight.w500,
                color: widget.isLiked ? activeColor : inactiveColor,
              ),
              child: Text('${widget.count}'),
            ),
          ],
        ),
      ),
    );
  }
}
