import 'package:fitness_app/main.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/widgets/common.dart';
import 'package:fitness_app/widgets/stale_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 디자인 리뷰 12/24
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.logout();
    demo.switchRole('user');
    resetStaleSessionAsk();
    demo.dateOverride = DateTime(2026, 12, 8); // 화요일
    demo.todayOverride = 1;
    demo.daysPerWeek = '6일';
  });
  tearDown(() {
    demo.logout();
    demo.dateOverride = DateTime(2026, 12, 7);
    demo.todayOverride = 0;
  });

  Future<void> openWorkout(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 6000);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    demo.tab = 2;
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(findText(text).last);
    await tester.pumpAndSettle();
    await tester.tap(findText(text).last);
    await tester.pumpAndSettle();
  }

  testWidgets('#1 체크 동그라미는 오늘 칸에만 있다', (tester) async {
    await openWorkout(tester);
    expect(find.byType(CheckCircle), findsNWidgets(demo.week[1].items.length));
    for (final day in ['월', '수']) {
      await tap(tester, day);
      expect(find.byType(CheckCircle), findsNothing);
      expect(findText(demo.week[day == '월' ? 0 : 2].items.first.name), findsOneWidget);
    }
    // 오늘은 완료한 뒤에도 체크한 것이 보인다 (리뷰 11/07 #2)
    demo.update(() {
      demo.checked.add(0);
      demo.markWorkoutDone();
    });
    await tap(tester, '화');
    expect(find.byType(CheckCircle), findsNWidgets(demo.week[1].items.length));
  });
}
