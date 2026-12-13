import 'package:fitness_app/data/mock_data.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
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

  testWidgets('#2 내 조건 맞춤 때문에 비면 끄는 길을 먼저 보여 주고, 고른 부위는 그대로 둔다', (tester) async {
    final place = demo.place, gear = [...demo.homeGear];
    addTearDown(() {
      demo.place = place;
      demo.homeGear = gear;
    });
    demo.place = '집';
    demo.homeGear = [];
    await openApp(tester);
    demoNavigatorKey.currentState!.pushNamed(Routes.exercisePick);
    await tester.pumpAndSettle();
    final chip = findText('이두').first;
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(findText('조건에 맞는 운동이 없어요'), findsOneWidget);
    expect(findTextContaining("'내 조건 맞춤'을 끄면"), findsOneWidget);
    final off = findText('내 조건 맞춤 끄기');
    await tester.ensureVisible(off);
    await tester.tap(off);
    await tester.pumpAndSettle();
    expect(findText('조건에 맞는 운동이 없어요'), findsNothing);
    expect(findTextContaining('덤벨 컬'), findsWidgets, reason: '이두 운동이 보인다');
  });

  testWidgets('디자인 리뷰 12/13 #2 메모 없이 사진만 기록한 글은 빈 줄이나 (설명 없음)을 보여 주지 않는다', (tester) async {
    final post = MealPost('오늘 간식', '(설명 없음)', '', isToday: true, replied: false, recordOnly: true);
    demo.mealPosts.insert(0, post);
    addTearDown(() => demo.mealPosts.remove(post));
    await openApp(tester);
    demo.update(() => demo.tab = 1);
    await tester.pumpAndSettle();
    expect(findText('(설명 없음)'), findsNothing);
  });
}
