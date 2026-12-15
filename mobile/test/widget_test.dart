import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/core/storage/app_preferences.dart';
import 'package:icephone_mobile/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('IcePhone App smoke test', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await AppPreferences.init();

    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const IcePhoneApp(isMock: true));
    await tester.pumpAndSettle();

    // 默认启动进入登录注册页
    expect(find.text('账号登录'), findsOneWidget);
    expect(find.text('新成员注册'), findsOneWidget);
    expect(find.text('若忘记密码，请联系管理员重置'), findsOneWidget);

    // 输入有效账号密码
    await tester.enterText(find.byType(TextFormField).first, '13800000001');
    await tester.enterText(find.byType(TextFormField).at(1), '123456');

    // 点击登录进入主界面
    await tester.tap(find.text('登 录'));
    await tester.pumpAndSettle();

    // 验证登录后底部导航栏渲染
    expect(find.text('消息'), findsOneWidget);
    expect(find.text('动态'), findsOneWidget);
    expect(find.text('我的'), findsOneWidget);
  });
}
