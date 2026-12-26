import 'package:fitness_app/data/mock_data.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/screens/records.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/state/workout_session.dart';
import 'package:fitness_app/widgets/stale_session.dart';
import 'package:fitness_app/widgets/streak_week.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

String _key(DateTime d) => '${d.year}-${d.month}-${d.day}';

/// 사용자 리뷰 12/19
void main() {
  final now = DateTime.now();
  final yesterday = DateTime(now.year, now.month, now.day - 1);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.logout();
    demo.switchRole('user');
    demo.dateOverride = null; // 날짜가 바뀌는 시험이라 실제 오늘을 쓴다
    resetStaleSessionAsk();
  });
  tearDown(() {
    demo.logout();
    demo.stateDay = DateTime.now();
    demo.dateOverride = DateTime(2026, 12, 7);
    demo.todayOverride = 0;
  });

  testWidgets('#1 어제 완료한 운동은 다음 날 앱을 새로 켜도 운동한 날로 남고, 오늘은 빈 채로 시작한다', (tester) async {
    SharedPreferences.setMockInitialValues({'role': 'user', 'consented': true, 'workoutDay': _key(yesterday), 'workoutDone': true});
    await demo.load();
    expect(demo.workoutDone, isFalse);
    expect(demo.didWorkoutOn(yesterday), isTrue);
    expect(dayMarkAgo(1), DayMark.workout);
    expect(demo.didWorkoutOn(now), isFalse);
  });

  testWidgets('#1 완료를 취소했으면 다음 날 기록에 남지 않는다', (tester) async {
    SharedPreferences.setMockInitialValues({'role': 'user', 'consented': true, 'workoutDay': _key(yesterday), 'workoutDone': false});
    await demo.load();
    expect(demo.didWorkoutOn(yesterday), isFalse);
  });

  testWidgets('#1 오늘 완료한 운동은 오늘로만 세고 지난 날짜에 또 넣지 않는다', (tester) async {
    demo.update(() => demo.workoutDone = true);
    await demo.save();
    demo.workoutDone = false;
    await demo.load();
    expect(demo.workoutDone, isTrue);
    expect(demo.extraWorkoutDays, isEmpty);
  });

  testWidgets('#2 켜 둔 채 날짜가 바뀌면 다시 열 때 오늘 값만 비우고, 완료한 날은 남긴다', (tester) async {
    tester.view.physicalSize = const Size(1200, 3600);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    demo.todayOverride = 0;
    demo.tab = 2;
    demo.workoutDone = true;
    demo.checked.add(demo.week[0].items.first.name);
    demo.eatenMeals.add(demo.todayMeals.first.title);
    demo.mealPosts.insert(0, const MealPost('오늘 점심', '비빔밥', '', isToday: true, recordOnly: true, replied: false));
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
    expect(findText('오늘 운동 완료'), findsOneWidget);

    // 하루가 지난 것처럼: 오늘 값은 어제 것, 요일은 다음 운동일
    demo.stateDay = yesterday;
    demo.todayOverride = 2;
    for (final st in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused,
      AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(st);
    }
    await tester.pumpAndSettle();
    expect(demo.workoutDone, isFalse);
    expect(demo.didWorkoutOn(yesterday), isTrue);
    expect(demo.checked, isEmpty);
    expect(demo.todayEatenKcal, 0);
    expect(demo.mealPosts.first.isToday, isFalse);
    expect(demo.mealPosts.first.date, '${yesterday.month}월 ${yesterday.day}일 점심');
    expect(findText('운동 시작'), findsOneWidget, reason: '새 오늘 칸이 열려 있다');
  });

  test('#2 날짜가 바뀌어도 끝내지 않은 운동은 남기고, 완료까지 한 운동은 닫는다 (리뷰 12/20 #1)', () {
    WorkoutSession running() => WorkoutSession([SessionExercise('벤치프레스', '8~12개', 2)], atHome: false, startedAt: yesterday);
    demo.session = running();
    demo.stateDay = yesterday;
    demo.startNewDay();
    expect(demo.session, isNotNull);

    demo.session = running();
    demo.workoutDone = true;
    demo.stateDay = yesterday;
    demo.startNewDay();
    expect(demo.session, isNull);
    expect(demo.didWorkoutOn(yesterday), isTrue);
  });

  test('#2 자정이 지난 뒤 저장해도 어제 값이 오늘로 굳지 않는다', () async {
    demo.workoutDone = true;
    demo.stateDay = yesterday;
    await demo.save();
    demo.workoutDone = false; // 앱을 새로 켠 상태
    demo.extraWorkoutDays.clear();
    await demo.load();
    expect(demo.workoutDone, isFalse);
    expect(demo.didWorkoutOn(yesterday), isTrue);
  });

  testWidgets("#3 '이번 주 운동 완료율'은 월요일부터 오늘까지 운동한 날을 센다", (tester) async {
    tester.view.physicalSize = const Size(1200, 3600);
    addTearDown(tester.view.reset);
    demo.dateOverride = DateTime(2026, 12, 12); // 토요일
    final done = [for (var ago = 0; ago < 6; ago++) dayMarkAgo(ago)].where((m) => m == DayMark.workout).length;
    expect(done, greaterThan(1));
    await tester.pumpWidget(const MaterialApp(home: RecordsScreen()));
    await tester.tap(findText('통계'));
    await tester.pumpAndSettle();
    expect(findText('$done / ${demo.workoutDaysThisWeek}일 완료'), findsOneWidget);
  });

  testWidgets('#4 운동 탭 안내의 오늘 요일은 실제 요일이다', (tester) async {
    tester.view.physicalSize = const Size(1200, 3600);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    demo.todayOverride = 5;
    demo.tab = 2;
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
    await tester.tap(findText('월'));
    await tester.pumpAndSettle();
    expect(findTextContaining('운동 완료는 오늘(토)과 어제(금) 루틴에서만'), findsOneWidget);
  });
}
