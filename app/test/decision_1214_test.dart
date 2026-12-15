import 'package:fitness_app/data/mock_data.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/state/workout_session.dart';
import 'package:fitness_app/widgets/stale_session.dart';
import 'package:fitness_app/widgets/streak_week.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 12/14에 주인이 고른 결정 d1212-1 · d1211-1 · d1210-1
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.switchRole('user');
    demo
      ..failMode = '정상'
      ..aiUsed = 2
      ..mealPosts.removeWhere((p) => p.isToday);
    demo.eatenMeals.clear();
    demo.eatenAmounts.clear();
  });
  tearDown(() {
    demo.eatenMeals.clear();
    demo.eatenAmounts.clear();
    demo.mealPosts.removeWhere((p) => p.isToday);
    demo.aiUsed = 2;
    demo.extraWorkoutDays.clear();
    demo.session = null;
  });

  Future<void> openApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
  }

  testWidgets('d1212-1 기록만 하면 먹은 양을 묻고, 식단표 칼로리로 오늘 먹은 칼로리에 센다', (tester) async {
    demo.aiUsed = 5;
    await openApp(tester);
    demoNavigatorKey.currentState!.pushNamed(Routes.mealPost);
    await tester.pumpAndSettle();
    final slot = demo.todayMeals.first.title;
    await tester.tap(findText(slot).first);
    await tester.enterText(find.byType(TextFormField), '샐러드');
    await tester.pumpAndSettle();
    final go = findText('기록만 하기');
    await tester.ensureVisible(go);
    await tester.tap(go);
    await tester.pumpAndSettle();
    expect(findText('$slot, 얼마나 먹었어요?'), findsOneWidget);
    expect(demo.todayEatenKcal, 0);
    await tester.tap(findTextContaining('다 먹음 · 약'));
    await tester.pumpAndSettle();
    expect(demo.todayEatenKcal, demo.todayMeals.first.kcal);
    expect(demo.aiUsed, 5, reason: 'AI 횟수는 그대로');
  });

  testWidgets('d1211-1 어제 기록으로 남기면 어제 날짜 운동으로 내 기록·최근 7일에 들어간다', (tester) async {
    resetStaleSessionAsk();
    final x = SessionExercise('벤치프레스', '8~12개', 2);
    x.sets.first
      ..kg = '40'
      ..done = true;
    // 시험은 날짜를 12/7로 고정해 두므로, 어제 운동 묻기(실제 날짜 기준)와 맞게 오늘 날짜로 푼다
    demo.dateOverride = DateTime.now();
    addTearDown(() => demo.dateOverride = DateTime(2026, 12, 7));
    final yesterday = demo.today.subtract(const Duration(days: 1));
    demo.session = WorkoutSession([x], atHome: false, startedAt: yesterday.add(const Duration(hours: 20)));
    await openApp(tester);
    await tester.tap(findText('어제 기록으로 남기기'));
    await tester.pumpAndSettle();
    expect(demo.didWorkoutOn(demo.today.subtract(const Duration(days: 1))), isTrue);
    expect(recentDayDone(1), isTrue);
    expect(findTextContaining('연속 기록에도 들어가요'), findsOneWidget);
    // 새로고침해도 남는다
    await demo.save();
    demo.extraWorkoutDays.clear();
    await demo.load();
    expect(demo.didWorkoutOn(demo.today.subtract(const Duration(days: 1))), isTrue);
  });
}
