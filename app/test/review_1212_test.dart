import 'package:fitness_app/data/mock_data.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 사용자 리뷰 12/12
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.switchRole('user');
  });

  Future<void> openApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
  }

  testWidgets('#1 식단 탭에서 기록만 한 끼니 줄을 누르면 AI 실패 화면 대신 사진·메모 창이 열린다', (tester) async {
    final slot = demo.todayMeals.first.title;
    final post = MealPost('오늘 $slot', '기록만 한 메모', '', isToday: true, replied: false, recordOnly: true);
    demo.mealPosts.insert(0, post);
    addTearDown(() => demo.mealPosts.remove(post));
    await openApp(tester);
    demo.update(() => demo.tab = 1);
    await tester.pumpAndSettle();
    final row = findTextContaining('올림 · 기록만').first;
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(findText('AI 답변을 받지 못했어요'), findsNothing);
    expect(findText('기록만 한 메모'), findsWidgets);
    expect(findText('지우기'), findsOneWidget);
  });
}
