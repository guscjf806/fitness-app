import 'dart:convert';

import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/screens/onboarding/body_info.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/state/workout_session.dart';
import 'package:fitness_app/widgets/stale_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

String _key(DateTime d) => '${d.year}-${d.month}-${d.day}';

/// 사용자 리뷰 12/20
void main() {
  final now = DateTime.now();
  final yesterday = DateTime(now.year, now.month, now.day - 1, 23, 30);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.logout();
    demo.switchRole('user');
    resetStaleSessionAsk();
  });
  tearDown(() {
    demo.logout();
    demo.stateDay = DateTime.now();
    demo.dateOverride = DateTime(2026, 12, 7);
    demo.todayOverride = 0;
  });

  Future<void> openApp(WidgetTester tester, {int tab = 0}) async {
    tester.view.physicalSize = const Size(1200, 3600);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    demo.tab = tab;
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
  }

  WorkoutSession running({DateTime? startedAt}) {
    final x = SessionExercise('벤치프레스', '8~12개', 2);
    x.sets.first
      ..kg = '40'
      ..done = true;
    return WorkoutSession([x], atHome: false, startedAt: startedAt);
  }

  /// 운동 진행 화면에서 '운동 완료'를 누른다
  Future<void> finishSession(WidgetTester tester) async {
    demoNavigatorKey.currentState!.pushNamed(Routes.session);
    await tester.pumpAndSettle();
    await tester.ensureVisible(findText('운동 완료'));
    await tester.tap(findText('운동 완료'));
    await tester.pump();
    expect(findTextContaining('진행 중인 운동이 없어요'), findsNothing);
    await tester.pumpAndSettle();
  }

  testWidgets('#1 운동을 끝내면 닫히고, 되돌리거나 완료를 취소하면 세트 기록 그대로 다시 이어 간다', (tester) async {
    await openApp(tester, tab: 2);
    final s = demo.session = running();
    await finishSession(tester);
    expect(demo.workoutDone, isTrue);
    expect(demo.session, isNull);
    await tester.tap(findText('되돌리기'));
    await tester.pumpAndSettle();
    expect(demo.workoutDone, isFalse);
    expect(demo.session, same(s));
    expect(findText('이어서 하기'), findsOneWidget);

    demo.update(demo.markWorkoutDone);
    await demo.save();
    demo.workoutDone = false;
    demo.finishedSession = null;
    await demo.load(); // 앱을 다시 켜도
    demo.update(demo.unmarkWorkoutDone);
    expect(demo.session!.doneSets, 1);
  });

  testWidgets('#1 예전 버전에서 완료해 둔 운동도 다음 날 다시 묻지 않는다', (tester) async {
    SharedPreferences.setMockInitialValues({
      'role': 'user', 'entered': true, 'consented': true, 'workoutDay': _key(yesterday), 'workoutDone': true,
      'session': jsonEncode(running(startedAt: yesterday).toJson()),
    });
    await demo.load();
    expect(demo.session, isNull);
    expect(demo.didWorkoutOn(yesterday), isTrue);
    await openApp(tester);
    expect(findText('어제 하던 운동이 있어요'), findsNothing);
  });

  testWidgets('#1 완료하지 않은 어제 운동은 그대로 묻는다', (tester) async {
    SharedPreferences.setMockInitialValues({
      'role': 'user', 'entered': true, 'consented': true, 'workoutDay': _key(yesterday), 'workoutDone': false,
      'session': jsonEncode(running(startedAt: yesterday).toJson()),
    });
    await demo.load();
    await openApp(tester);
    expect(findText('어제 하던 운동이 있어요'), findsOneWidget);
  });

  testWidgets('#2 루틴을 만든 적이 없으면 예시라고 알리고, 만들기는 몸 정보부터 묻는다', (tester) async {
    demo.planMade = false;
    for (final tab in [2, 1, 0]) {
      await openApp(tester, tab: tab);
      expect(findText('아직 예시예요'), findsOneWidget, reason: '탭 $tab');
    }
    await tester.tap(findText('식단·운동 루틴 만들기'));
    await tester.pumpAndSettle();
    expect(findText('기간 선택'), findsNothing);
    expect(find.byType(BodyInfoScreen), findsOneWidget);
  });

  testWidgets('#2 몸 정보를 적었으면 바로 기간 선택으로, 만든 뒤에는 안내가 없다', (tester) async {
    demo.planMade = false;
    demo.calorieCalculated = true;
    await openApp(tester);
    await tester.tap(findText('식단·운동 루틴 만들기'));
    await tester.pumpAndSettle();
    expect(findText('기간 선택'), findsOneWidget);
    demo.planMade = true;
    demoNavigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    demo.update(() {});
    await tester.pumpAndSettle();
    expect(findText('아직 예시예요'), findsNothing);
  });

  testWidgets('#3 어제 시작해 12시를 넘겨 끝낸 운동은 어제 기록이고 오늘은 그대로다', (tester) async {
    await openApp(tester, tab: 2);
    final s = demo.session = running(startedAt: yesterday);
    await finishSession(tester);
    expect(demo.didWorkoutOn(yesterday), isTrue);
    expect(demo.workoutDone, isFalse);
    expect(demo.checked, isEmpty);
    expect(demo.session, isNull);
    expect(demo.lastWeights['벤치프레스'], '40');
    expect(findTextContaining('어제 운동으로 기록했어요'), findsOneWidget);
    expect(findText('운동 시작'), findsOneWidget);
    await tester.tap(findText('되돌리기'));
    await tester.pumpAndSettle();
    expect(demo.didWorkoutOn(yesterday), isFalse);
    expect(demo.session, same(s));
    expect(demo.lastWeights.containsKey('벤치프레스'), isFalse);
  });

  testWidgets('#3 12시 전에 체크해 두고 지나서 완료 체크를 누르면 어제 기록이다', (tester) async {
    await openApp(tester, tab: 2);
    demo.update(() => demo.checked.add(demo.todayWorkout.items.first.name));
    await tester.pumpAndSettle();
    demo.stateDay = yesterday;
    await tester.scrollUntilVisible(findText('기록 없이 완료 체크만 하기'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(findText('기록 없이 완료 체크만 하기'));
    await tester.pumpAndSettle();
    expect(demo.workoutDone, isFalse);
    expect(demo.checked, isEmpty);
    expect(demo.didWorkoutOn(yesterday), isTrue);
    await tester.tap(findText('되돌리기'));
    await tester.pumpAndSettle();
    expect(demo.didWorkoutOn(yesterday), isFalse);
  });

  testWidgets('#5 첫 주에서 시작하기 전 요일은 휴식이 아니라 시작 전이다', (tester) async {
    demo.dateOverride = DateTime(2026, 12, 10); // 목요일
    demo.todayOverride = 3;
    demo.planStartedOn = DateTime(2026, 12, 10);
    await openApp(tester, tab: 2);
    expect(findText('휴식'), findsNWidgets([4, 5, 6].where((i) => demo.week[i].isRest).length));
    await tester.tap(findText('화'));
    await tester.pumpAndSettle();
    expect(findText('시작하기 전이에요. 첫 운동일은 목요일이에요.'), findsOneWidget);
    expect(findTextContaining('쉬는 날도 기록으로 인정돼요'), findsNothing);
  });
}
