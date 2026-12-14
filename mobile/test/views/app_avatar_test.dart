import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/core/theme/app_theme.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/views/common/app_avatar.dart';

void main() {
  group('AppAvatar Component Tests', () {
    testWidgets('Renders last character of name for male with light blue background',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppAvatar(
              name: '李云泽',
              gender: UserGender.male,
              size: 44,
            ),
          ),
        ),
      );

      // 验证仅显示名字最后一个字“泽”
      expect(find.text('泽'), findsOneWidget);
      expect(find.text('李'), findsNothing);

      // 验证容器背景色为浅蓝色
      final containerFinder = find.byType(Container).first;
      final container = tester.widget<Container>(containerFinder);
      final decoration = container.decoration as BoxDecoration;
      expect(decoration.color, equals(AppTheme.maleAvatarBg));
    });

    testWidgets('Renders last character of name for female with light red background',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppAvatar(
              name: '苏晓月',
              gender: UserGender.female,
              size: 44,
            ),
          ),
        ),
      );

      // 验证仅显示名字最后一个字“月”
      expect(find.text('月'), findsOneWidget);
      expect(find.text('苏'), findsNothing);

      // 验证容器背景色为浅红色
      final containerFinder = find.byType(Container).first;
      final container = tester.widget<Container>(containerFinder);
      final decoration = container.decoration as BoxDecoration;
      expect(decoration.color, equals(AppTheme.femaleAvatarBg));
    });
  });
}
