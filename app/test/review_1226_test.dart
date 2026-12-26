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

  testWidgets('#3 처음 쓰는 사람의 몸 정보는 빈칸이고, 비우고 다음을 누르면 알려 준다', (tester) async {
    demo.logout();
    final example = demo.tdee.target;
    await openApp(tester);
    demoNavigatorKey.currentState!.pushNamed(Routes.body);
    await tester.pumpAndSettle();
    expect((demo.sex, demo.height, demo.age, demo.weight), ('', '', '', ''));
    expect(findText('예: 165'), findsOneWidget);
    await tap(tester, '다음');
    expect(findText('성별을 골라 주세요'), findsOneWidget);
    expect(findText('나이를 숫자로 적어 주세요'), findsOneWidget);
    expect(findText('1 / 3단계'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10)); // 안내 띠가 버튼을 가리지 않게
    await tester.pumpAndSettle();
    await tap(tester, '여');
    for (final (label, v) in [('키 (cm)', '165'), ('나이 (만)', '35'), ('몸무게 (kg)', '60')]) {
      await tester.enterText(find.widgetWithText(TextFormField, label), v);
    }
    await tap(tester, '다음');
    expect(findText('2 / 3단계'), findsOneWidget);
    expect(demo.tdee.target, isNot(example));
  });

  test('#3 예전 버전이 저장한 예시 값은 비우고, 직접 적은 값은 남긴다', () async {
    for (final (weight, want) in [('72', ''), ('71', '71')]) {
      demo.logout();
      demo.sex = '남';
      demo.height = '175';
      demo.age = '30';
      demo.weight = weight;
      await demo.save();
      await demo.load();
      expect(demo.weight, want);
    }
  });

  test('#4 아픈 부위를 넣어 루틴이 바뀌어도 다른 운동이 체크되지 않는다', () {
    demo.checked.add('벤치프레스');
    expect(demo.checkedToday, {'벤치프레스'});
    demo.update(() => demo.painAreas = ['어깨']);
    expect(demo.todayWorkout.items.map((x) => x.name), isNot(contains('벤치프레스')));
    expect(demo.checkedToday, isEmpty);
  });

  test('#4 예전에 번호로 저장한 체크도 이름으로 읽는다', () async {
    demo.checked.add('벤치프레스');
    await demo.save();
    final p = await SharedPreferences.getInstance();
    await p.setStringList('checked', ['0', '99']);
    demo.checked.clear();
    await demo.load();
    expect(demo.checked, {demo.todayWorkout.items.first.name});
  });
}
