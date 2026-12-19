import 'package:fitness_app/data/mock_data.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/widgets/streak_week.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 결정 dd1215-restday: 최근 7일 동그라미에 쉬는 날을 따로 표시 (rest-mark)
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.switchRole('user');
  });

  test('운동한 날·쉬는 날 계산은 달력과 같다', () {
    for (final ago in recentDoneDaysAgo) {
      expect(dayMarkAgo(ago), DayMark.workout);
    }
    for (final ago in recentRestDaysAgo) {
      expect(dayMarkAgo(ago), DayMark.rest);
    }
  });

  testWidgets("홈 최근 7일에 쉬는 날은 '쉼'으로 나오고, 읽어 주는 문구가 운동과 쉼을 나눈다", (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
    final week = find.byType(StreakWeek).first;
    final rests = [for (var k = 1; k < 7; k++) if (recentRestDaysAgo.contains(k)) k].length;
    final workouts = [for (var k = 0; k < 7; k++) dayMarkAgo(k)].where((m) => m == DayMark.workout).length;
    expect(rests, greaterThan(0));
    expect(find.descendant(of: week, matching: findText('쉼')), findsNWidgets(rests));
    // 홈에서는 연속 기록 줄 버튼이 문구를 합쳐 읽으므로, 동그라미 묶음에 붙인 문구 자체를 확인한다
    final label = tester.widget<Semantics>(find.descendant(of: week, matching: find.byType(Semantics)).first).properties.label;
    expect(label, '최근 7일 중 운동 $workouts일, 쉼 $rests일');
  });

  testWidgets('디자인 리뷰 12/19 #1 오늘 식단만 올리면 운동 수에 넣지 않고 식단을 기록했다고 읽는다', (tester) async {
    expect(demo.workoutDone, isFalse);
    final before = [for (var k = 0; k < 7; k++) dayMarkAgo(k)].where((m) => m == DayMark.workout).length;
    final slot = demo.todayMeals.first.title;
    demo.eatenMeals.add(slot);
    addTearDown(() => demo.eatenMeals.remove(slot));
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: StreakWeek())));
    final label = tester.widget<Semantics>(find.descendant(of: find.byType(StreakWeek), matching: find.byType(Semantics)).first).properties.label;
    expect(label, startsWith('최근 7일 중 운동 $before일, '));
    expect(label, endsWith(', 오늘 식단 기록함'));
    expect(recentDayMark(0), DayMark.workout, reason: '오늘 불꽃은 그대로 켜진다');
  });
}
