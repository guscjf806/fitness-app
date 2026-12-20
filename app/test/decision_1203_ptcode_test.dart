import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 결정 d1203-1 = start-and-profile
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.logout();
  });
  tearDown(() => demo.logout());

  Future<void> openStart(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 3000);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const FitnessApp());
    demoNavigatorKey.currentState!.pushNamedAndRemoveUntil(Routes.start, (_) => false);
    await tester.pumpAndSettle();
    await tester.tap(findText('PT 코드가 있어요'));
    await tester.pumpAndSettle();
    expect(findText('간편하게 시작해요'), findsOneWidget);
    // 디자인 리뷰 12/20 #1 왜 로그인하는지 화면에 남아 있고, 버튼을 가리는 알림 띠는 없다
    expect(findText('PT 코드는 내 계정에 연결해요. 로그인하면 코드 입력으로 이어져요.'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  }

  testWidgets('시작 화면에서 누르고 로그인하면 PT 코드 화면으로 이어지고, 뒤로 가면 홈이다', (tester) async {
    await openStart(tester);
    demo.consented = true; // 동의를 마친 계정
    await tester.tap(findText('카카오로 시작하기'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'PT 코드 입력'), findsOneWidget);
    expect(demo.continueToPtCode, isFalse);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('로그인 화면에서 뒤로 나가면 이어 가지 않는다', (tester) async {
    await openStart(tester);
    expect(demo.continueToPtCode, isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(demo.continueToPtCode, isFalse);
  });
}
