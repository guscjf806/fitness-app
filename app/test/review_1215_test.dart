import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/services/auth_service.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 사용자 리뷰 12/15
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.switchRole('user');
  });
  tearDown(() => AuthService.saveConsentOverride = null);

  Future<void> openApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
  }

  testWidgets('#1 이벤트 알림을 끄다 계정 저장에 실패하면 스위치를 되돌리고 알린다', (tester) async {
    AuthService.saveConsentOverride = ({required bool marketing, DateTime? at}) async => false;
    demo.marketingOptIn = true;
    await openApp(tester);
    demo.update(() => demo.tab = 4);
    await tester.pumpAndSettle();
    final row = findText('이벤트·혜택 알림');
    final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;
    await tester.scrollUntilVisible(row, 200, scrollable: page);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.ancestor(of: row, matching: find.byType(SwitchRow)), matching: find.byType(Switch)));
    await tester.pumpAndSettle();
    expect(demo.marketingOptIn, isTrue, reason: '저장 못 했으면 켜진 그대로');
    expect(findTextContaining('저장하지 못했어요'), findsOneWidget);
    expect(findTextContaining('받지 않기로 했어요'), findsNothing);
  });
  testWidgets('#2 운동 고르기에서 하트를 누르면 즐겨찾기 바뀐 것을 알리고, 고르기는 그대로', (tester) async {
    demo.favorites.clear();
    addTearDown(demo.favorites.clear);
    await openApp(tester);
    demoNavigatorKey.currentState!.pushNamed(Routes.exercisePick);
    await tester.pumpAndSettle();
    final heart = find.byTooltip('즐겨찾기').first;
    await tester.ensureVisible(heart);
    await tester.tap(heart);
    await tester.pumpAndSettle();
    expect(demo.favorites, hasLength(1));
    expect(findTextContaining('즐겨찾기에 넣었어요'), findsOneWidget);
  });
}
