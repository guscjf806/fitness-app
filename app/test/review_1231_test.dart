import 'package:fitness_app/data/mock_data.dart';
import 'package:fitness_app/logic/pt_booking.dart';
import 'package:fitness_app/logic/pt_class.dart';
import 'package:fitness_app/logic/pt_routine.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/state/workout_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 리뷰 12/31. 오늘은 12월 7일 월요일
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.switchRole('trainer');
    demo.sentLogs.clear();
    demo.resetRoutines();
  });

  Future<void> open(WidgetTester tester, String route) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 844);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
    demoNavigatorKey.currentState!.pushNamed(route);
    await tester.pumpAndSettle();
  }

  testWidgets('#1 종목이 바뀌면 맨 위에서 시작하고, 세트를 더할 때는 그 자리에 있는다', (tester) async {
    demo.switchRole('user');
    addTearDown(() => demo.session = null);
    demo.session = WorkoutSession([SessionExercise('벤치프레스', '8~12개', 5), SessionExercise('랫 풀다운', '8~12개', 5)], atHome: false);
    await open(tester, Routes.session);
    final list = find.byType(ListView).last;
    double at() => tester.state<ScrollableState>(find.descendant(of: list, matching: find.byType(Scrollable)).first).position.pixels;
    Future<void> down() async {
      await tester.drag(list, const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(at(), greaterThan(0));
    }

    await down();
    await tester.tap(findText('+ 세트 추가'));
    await tester.pumpAndSettle();
    expect(at(), greaterThan(0));
    await tester.tap(findText('다음 운동'));
    await tester.pumpAndSettle();
    expect(findText('랫 풀다운').hitTestable(), findsOneWidget);
    expect(at(), 0);
    await down();
    await tester.tap(find.bySemanticsLabel(RegExp('^1번째 벤치프레스')));
    await tester.pumpAndSettle();
    expect(at(), 0);
    await down();
    await tester.fling(list, const Offset(-250, 0), 1200);
    await tester.pumpAndSettle();
    expect(findText('랫 풀다운').hitTestable(), findsOneWidget);
  });
}
