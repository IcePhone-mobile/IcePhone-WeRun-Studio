import 'package:flutter/material.dart';
import 'package:icephone_mobile/core/theme/app_theme.dart';
import 'package:icephone_mobile/data/models/user_model.dart';

/// 组织成员统一规范头像组件
/// 严格遵守约束：
/// 1. 用户不能自定义头像，统一提取姓名的最后一个字作为头像文本；
/// 2. 性别为男：头像背景颜色为柔和浅蓝色；
/// 3. 性别为女：头像背景颜色为柔和浅红色；
/// 4. 颜色均定义在 AppTheme 中，禁止硬编码与刺眼撞色。
class AppAvatar extends StatelessWidget {
  final String name;
  final UserGender? gender;
  final double size;
  final double? fontSize;

  const AppAvatar({
    super.key,
    required this.name,
    this.gender,
    this.size = 40,
    this.fontSize,
    // 兼容历史参数签名，严禁加载网络自定义头像
    String? url,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final avatarChar = trimmed.isNotEmpty ? trimmed.characters.last : '?';
    final effectiveGender = gender ?? UserGender.male;
    final bgColor = AppTheme.getAvatarBgColor(context, effectiveGender);
    final textColor = AppTheme.getAvatarTextColor(context, effectiveGender);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.26), // 现代企业级平滑 Squircle 造型 (如 40dp 对应 10.4dp 圆角)
        color: bgColor,
        border: Border.all(
          color: textColor.withValues(alpha: 0.18),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: textColor.withValues(alpha: 0.08),
            blurRadius: 4,
            offset: const Offset(0, 1.5),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        avatarChar,
        style: TextStyle(
          fontSize: fontSize ?? (size * 0.44),
          fontWeight: FontWeight.w600,
          color: textColor,
          letterSpacing: -0.2,
          height: 1.0,
        ),
      ),
    );
  }
}
