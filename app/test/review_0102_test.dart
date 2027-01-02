import 'package:fitness_app/data/mock_data.dart';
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

/// 사용자 관점 리뷰 01/02
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> open(WidgetTester tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 860);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const FitnessApp());
    demo.switchRole('user');
    demoNavigatorKey.currentState!.pushNamedAndRemoveUntil(Routes.main, (_) => false);
    await tester.pumpAndSettle();
  }

  WorkoutSession bench({int sets = 2}) => WorkoutSession([SessionExercise('벤치프레스', '8~12개', sets)..prefillKg('20')], atHome: false);

  test('#1 완료한 세트의 무게는 따라 바뀌지 않는다', () {
    final ex = SessionExercise('벤치프레스', '8~12개', 4)..prefillKg('20');
    for (final s in ex.sets.take(3)) {
      s.done = true;
    }
    ex.copyKgDown(0, '15');
    expect([for (final s in ex.sets) s.kg], ['15', '20', '20', '15']);
  });

  test('#2 지난달에 채운 배지와 최장 기록으로 받은 배지는 남는다', () {
    demo.extraWorkoutDays.clear();
    expect(demo.hasBadge(DemoState.monthBadge), isFalse);
    demo.extraWorkoutDays.addAll([for (var d = 1; d <= 20; d++) '2026-11-$d']);
    addTearDown(demo.extraWorkoutDays.clear);
    expect(demo.hasBadge(DemoState.monthBadge), isTrue);
    expect(demo.streak < 7 && demo.hasBadge(DemoState.weekStreakBadge), isTrue);
  });

  test('#2 받은 배지는 앱을 다시 켜도 남고, 로그아웃하면 지운다', () async {
    demo.earnedBadges.add(DemoState.monthBadge);
    await demo.save();
    demo.earnedBadges.clear();
    await demo.load();
    expect(demo.hasBadge(DemoState.monthBadge), isTrue);
    demo.clearAccountData();
    expect(demo.hasBadge(DemoState.monthBadge), isFalse);
  });

  test('#3 수업루틴을 짠 뒤 설정을 바꾸면 무엇이 바뀌었는지 알린다', () {
    final mine = ClassPrefs();
    final prefs = RoutinePrefs();
    Map<String, String> basis([int plus = 0]) =>
        ClassInput.of(member: '박서연', logs: const [], prefs: prefs, mine: mine, date: todayDate.add(Duration(days: plus))).basis;
    final made = basis();
    expect(changedNote(made, basis()), '');
    expect(changedNote(made, basis(2)), '수업 날짜가 바뀌었어요. 다시 짜 주세요');
    mine
      ..rehab = true
      ..tie = true;
    expect(changedNote(made, basis()), '재활 여부와 슈퍼세트 묶기가 바뀌었어요. 다시 짜 주세요');
    mine
      ..rehab = false
      ..tie = false
      ..before = 30;
    expect(changedNote(made, basis()), '수업 횟수가 바뀌었어요. 다시 짜 주세요');
    // 전에 저장한 루틴에 없는 항목은 견주지 않는다
    expect(changedNote({basisPains: ''}, basis(2)), '');
    expect(changedNote({basisDays: '1', basisPains: ''}, {basisDays: '2', basisPains: '허리'}), '수업 요일과 불편한 부위가 바뀌었어요. 다시 짜 주세요');
  });

  testWidgets('#4 추가한 운동을 빼면 하던 운동에서도 빠지고, 한 세트가 있으면 묻는다', (tester) async {
    await open(tester);
    addTearDown(() {
      demo.session = null;
      demo.addedExercises.clear();
      demo.tab = 0;
    });
    demo.addedExercises.add('케이블 컬');
    final added = SessionExercise('케이블 컬', '8~12개', 3);
    demo.session = bench()..items.add(added);
    added.sets.first.done = true;
    demo.update(() => demo.tab = 2);
    await tester.pumpAndSettle();
    Future<void> remove() async {
      final x = find.byTooltip('케이블 컬 빼기');
      await tester.scrollUntilVisible(x, 200, scrollable: find.byType(Scrollable).hitTestable().first);
      await tester.ensureVisible(x);
      await tester.pumpAndSettle();
      await tester.tap(x);
      await tester.pumpAndSettle();
    }

    await remove();
    expect(findText('기록한 1세트가 사라져요. 뺄까요?'), findsOneWidget);
    await tester.tap(findText('그대로 두기'));
    await tester.pumpAndSettle();
    expect((demo.session!.items.length, demo.addedExercises.length), (2, 1));
    await remove();
    await tester.tap(findText('빼기'));
    await tester.pumpAndSettle();
    expect((demo.session!.items.length, demo.addedExercises.length), (1, 0));
  });

  testWidgets('#5 이상한 무게와 횟수는 완료하지 않고 알린다', (tester) async {
    await open(tester);
    addTearDown(() => demo.session = null);
    demo.session = bench();
    final sets = demo.session!.items.first.sets;
    demoNavigatorKey.currentState!.pushNamed(Routes.session);
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    Future<void> check() async {
      await tester.tap(find.byTooltip('1세트 완료'));
      await tester.pump(const Duration(seconds: 1));
    }

    await tester.enterText(fields.at(0), '4000');
    await check();
    expect(sets.first.done, isFalse);
    expect(findTextContaining('무게를 확인해 주세요'), findsOneWidget);
    await tester.enterText(fields.at(0), '40');
    await tester.pump();
    expect(findTextContaining('확인해 주세요'), findsNothing);
    await tester.enterText(fields.at(1), '0');
    await check();
    expect(sets.first.done, isFalse);
    expect(findTextContaining('횟수를 확인해 주세요'), findsOneWidget);
    expect(tester.takeException(), isNull);
    sets.first
      ..reps = '10'
      ..done = true;
    // 완료한 뒤에 이상하게 고치면 완료가 풀린다
    await tester.enterText(fields.at(0), '4000');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(sets.first.done, isFalse);
    expect(findTextContaining('무게를 확인해 주세요'), findsOneWidget);
  });

  testWidgets("#6 세트를 기록하고 나온 사람에게는 '이어서 하기'를 알린다", (tester) async {
    await open(tester);
    addTearDown(() {
      demo.session = null;
      demo.tab = 0;
    });
    demo.session = bench()..items.first.sets.first.done = true;
    demo.update(() => demo.tab = 2);
    await tester.pumpAndSettle();
    final button = findText('완료 체크만 하기');
    await tester.scrollUntilVisible(button, 200, scrollable: find.byType(Scrollable).hitTestable().first);
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pump();
    expect(findTextContaining('하던 운동이 있어요'), findsOneWidget);
  });
}
