import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// AI 답변 화면의 '확인' 버튼 (사용자 요청 2026-12-31)
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.logout();
    demo.switchRole('user');
  });
  tearDown(demo.logout);

  Future<void> post(WidgetTester tester, {double scale = 1}) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const FitnessApp());
    demoNavigatorKey.currentState!.pushNamed(Routes.mealPost);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byType(TextFormField), 200, scrollable: find.byType(Scrollable).last);
    await tester.enterText(find.byType(TextFormField), '확인 버튼 시험');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(findText('올리기'), 200, scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    await tester.tap(findText('올리기'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  testWidgets('답변이 온 뒤 확인을 누르면 창이 닫히고 올린 식단이 남는다', (tester) async {
    await post(tester);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    // 작은 화면에서도 스크롤하지 않고 바로 보인다
    expect(findText('확인').hitTestable(), findsOneWidget);
    expect(findTextContaining('남아 있어요'), findsOneWidget);
    await tester.tap(findText('확인'));
    await tester.pumpAndSettle();
    expect(findText('AI 답변'), findsNothing);
    expect(demo.mealPosts.first.note, '확인 버튼 시험');
    expect(demo.mealPosts.first.replied, isTrue);
  });

  testWidgets('답변을 기다리는 중에 확인을 눌러도 식단이 남고 답변이 온다', (tester) async {
    await post(tester);
    await tester.tap(findText('확인'));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(demo.mealPosts.first.note, '확인 버튼 시험');
    expect(demo.mealPosts.first.replied, isTrue);
  });

  testWidgets('답변을 못 받아도 큰 글씨에서 확인과 안내가 넘치지 않는다', (tester) async {
    demo.failMode = 'AI 실패';
    addTearDown(() => demo.failMode = '정상');
    await post(tester, scale: 2);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    expect(findText('확인').hitTestable(), findsOneWidget);
  });
}
