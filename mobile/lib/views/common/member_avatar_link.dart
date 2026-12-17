import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/views/common/app_avatar.dart';
import 'package:icephone_mobile/views/profile/member_profile_view.dart';

/// 可点击的组织成员头像
class MemberAvatarLink extends StatelessWidget {
  final String userId;
  final String name;
  final UserGender? gender;
  final double size;
  final double? fontSize;


  final bool openedFromOwnChat;

  final VoidCallback? onReturn;

  const MemberAvatarLink({
    super.key,
    required this.userId,
    required this.name,
    this.gender,
    this.size = 40,
    this.fontSize,
    this.openedFromOwnChat = false,
    this.onReturn,
  });

  @override
  Widget build(BuildContext context) {
    final avatar = AppAvatar(
      name: name,
      gender: gender,
      size: size,
      fontSize: fontSize,
    );

    if (userId.trim().isEmpty) {
      return avatar;
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => MemberProfileView(
              memberId: userId,
              fallbackName: name,
              openedFromOwnChat: openedFromOwnChat,
            ),
          ),
        );
        onReturn?.call();
      },
      child: avatar,
    );
  }
}
