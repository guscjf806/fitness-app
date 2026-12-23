import 'package:fitness_app/data/food_prices.dart';
import 'package:fitness_app/logic/meal_cost.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/widgets/stale_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 사용자 리뷰 12/23과 결정 d1219-1·d1220-1
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.logout();
    demo.switchRole('user');
    resetStaleSessionAsk();
    foodPrices
      ..clear()
      ..addAll(foodPriceSnapshot);
  });
  tearDown(() {
    demo.logout();
    demo.stateDay = DateTime.now();
    demo.dateOverride = DateTime(2026, 12, 7);
    demo.todayOverride = 0;
  });

  Future<void> openApp(WidgetTester tester, {int tab = 0}) async {
    tester.view.physicalSize = const Size(1200, 6000);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    demo.tab = tab;
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(findText(text).last);
    await tester.pumpAndSettle();
    await tester.tap(findText(text).last);
    await tester.pumpAndSettle();
  }

  testWidgets('#1 로그아웃하면 이 폰의 기록이 지워진다고 알린다', (tester) async {
    await openApp(tester, tab: 4);
    await tester.scrollUntilVisible(findText('로그아웃'), 200, scrollable: find.byType(Scrollable).first);
    await tap(tester, '로그아웃');
    expect(findTextContaining('로그아웃하면 지워지고 되돌릴 수 없어요'), findsOneWidget);
    expect(findTextContaining('계정에 그대로'), findsNothing);
    await tap(tester, '그만두기');
    expect(demo.isGuest, isFalse);
  });

  testWidgets('#2 예산을 고르기 전에 지금 금액과 가장 저렴한 금액이 보이고, 간식 선택에 따라 바뀐다', (tester) async {
    await openApp(tester, tab: 1);
    await tap(tester, '예산에 맞춰 짜기');
    String line(bool snack) =>
        '지금 식단은 일주일에 ${demo.weekCostWith(snack: snack).text}, 가장 저렴하게 바꾸면 약 ${formatWon(demo.minWeekCost(snack: snack))}이에요.';
    expect(line(true), isNot(line(false)));
    expect(findText(line(true)), findsOneWidget);
    await tap(tester, '아니요');
    expect(findText(line(false)), findsOneWidget);
  });
}
