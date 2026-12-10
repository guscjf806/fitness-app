import 'package:fitness_app/main.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/widgets/streak_week.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 사용자 리뷰 12/10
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

  testWidgets('#1 내 기록 최근 7일 요일과 달력은 오늘 날짜 기준이고, 홈과 같은 계산을 쓴다', (tester) async {
    // 고정 날짜 2026-12-07(월): 6일 전은 화요일
    expect(recentDayName(6), '화');
    expect(recentDayName(1), '일');
    expect(recentDayName(0), '오늘');
    await openApp(tester);
    demo.update(() => demo.tab = 3);
    await tester.pumpAndSettle();
    expect(findText('내 기록'), findsWidgets);
    await tester.tap(findText('통계'));
    await tester.pumpAndSettle();
    expect(findText('이번 달 운동 달력 (12월)'), findsOneWidget);
    expect(findText('31'), findsOneWidget);
  });
}
