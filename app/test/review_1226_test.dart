import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/widgets/streak_week.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 사용자 관점 리뷰 12/26
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.logout();
    demo.switchRole('user');
  });
  tearDown(() => demo.logout());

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
    if (findText(text).evaluate().isEmpty) {
      await tester.dragUntilVisible(findText(text), find.byType(Scrollable).last, const Offset(0, -300));
    }
    await tester.ensureVisible(findText(text).last);
    await tester.pumpAndSettle();
    await tester.tap(findText(text).last);
    await tester.pumpAndSettle();
  }

  testWidgets('#1 내 기록에서 쉬기 모드를 켜고 끌 수 있다', (tester) async {
    addTearDown(() => demo.restMode = false);
    demo.restMode = false;
    await openApp(tester);
    demoNavigatorKey.currentState!.pushNamed(Routes.records);
    await tester.pumpAndSettle();
    bool on() => tester.widget<Switch>(find.byType(Switch)).value;
    await tester.ensureVisible(find.byType(Switch));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect((on(), demo.restMode), (true, true));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect((on(), demo.restMode), (false, false));
  });

  testWidgets('#1 몸무게를 저장하면 홈에 바로 표시되고, 식단을 기록하면 오늘 동그라미가 켜진다', (tester) async {
    await openApp(tester);
    await tap(tester, '이번 주 몸무게 기록');
    await tester.enterText(find.byType(TextField).last, '72');
    await tap(tester, '기록하기');
    expect(findTextContaining('72kg'), findsWidgets);
    expect(findText('고치기'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).last, const Offset(0, 3000));
    await tester.pumpAndSettle();
    String label() => tester.widget<Semantics>(find.descendant(of: find.byType(StreakWeek), matching: find.byType(Semantics)).first).properties.label!;
    expect(label(), isNot(contains('오늘 식단 기록함')));
    demo.update(() => demo.eatenMeals.add(demo.todayMeals.first.title));
    await tester.pumpAndSettle();
    expect(label(), contains('오늘 식단 기록함'));
  });

  testWidgets('#2 몸 정보에서 몸무게를 고치면 이번 주 기록도 바뀐다', (tester) async {
    demo.weight = '72';
    demo.weightLogs = [WeightLog(DateTime(2026, 11, 30), 73), WeightLog(demo.today, 72)];
    await openApp(tester);
    demoNavigatorKey.currentState!.pushNamed(Routes.body, arguments: 'edit');
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, '몸무게 (kg)'), '65');
    await tap(tester, '저장하기');
    expect([for (final w in demo.weightLogs) w.kg], [73, 65]);
  });

  test('#2 이번 주 기록이 없으면 새로 넣고, 바꾸지 않았으면 그대로 둔다', () {
    demo.weight = '65';
    demo.weightLogs = [];
    demo.syncWeightLog('65');
    expect(demo.weightLogs, isEmpty);
    demo.weightLogs = [WeightLog(DateTime(2026, 11, 30), 72)];
    demo.syncWeightLog('72');
    expect([for (final w in demo.weightLogs) w.kg], [72, 65]);
    demo.syncWeightLog('72');
    expect(demo.weightLogs, hasLength(2));
  });
}
