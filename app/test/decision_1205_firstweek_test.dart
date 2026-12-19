import 'package:fitness_app/logic/routine.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 결정 d1205-1 = start-today: 주 중간에 처음 시작하면 그날이 첫 운동일
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    demo.logout();
    demo.dateOverride = DateTime(2026, 12, 7);
    demo.todayOverride = 0;
  });

  test('시작한 날이 첫 운동일이고 남은 날에 나눠 넣는다', () {
    expect(firstWeekDays(3, 0), [0, 2, 4], reason: '월요일 시작은 표 그대로');
    expect(firstWeekDays(3, 1), [1, 3, 5]);
    expect(firstWeekDays(3, 2), [2, 5]);
    expect(firstWeekDays(3, 5), [5]);
    expect(firstWeekDays(4, 1), [1, 2, 4, 5]);
    expect(firstWeekDays(5, 3), [3, 4, 5]);
    for (var per = 2; per <= 6; per++) {
      for (var start = 1; start < 7; start++) {
        final days = firstWeekDays(per, start);
        expect(days.first, start);
        expect(days.length, lessThanOrEqualTo(per));
        expect(days.toSet().length, days.length);
        if (start < 6) expect(days.last, lessThan(6), reason: '다음 주 월요일과 붙지 않게 일요일은 쉰다');
        if (per <= 3) {
          for (var i = 1; i < days.length; i++) {
            expect(days[i] - days[i - 1], greaterThan(1), reason: '주 $per일, 시작 $start');
          }
        }
      }
    }
  });

  testWidgets('토요일에 처음 시작하면 오늘 운동을 시작할 수 있고, 다음 주는 월·수·금', (tester) async {
    tester.view.physicalSize = const Size(1200, 3600);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    demo.switchRole('user');
    demo.dateOverride = DateTime(2026, 12, 12);
    demo.todayOverride = 5;
    demo.planStartedOn = DateTime(2026, 12, 12);
    demo.tab = 2;
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
    expect(findText('운동 시작'), findsOneWidget);
    expect(demo.workoutDaysThisWeek, 1);
    expect(findTextContaining('다음 주부터는 월·수·금요일에 운동해요'), findsOneWidget);

    demo.dateOverride = DateTime(2026, 12, 14);
    expect(demo.inFirstWeek, isFalse);
    expect([for (var i = 0; i < 7; i++) if (!demo.week[i].isRest) i], [0, 2, 4]);
  });

  test('일요일에 시작하면 다음 날 월요일과 다른 운동이다', () {
    demo.planStartedOn = DateTime(2026, 12, 13);
    demo.dateOverride = DateTime(2026, 12, 13);
    final sunday = demo.week[6].title;
    demo.dateOverride = DateTime(2026, 12, 14);
    expect(sunday, isNot(demo.week[0].title));
  });

  test('시작한 날은 앱을 다시 켜도 남는다', () async {
    demo.planStartedOn = DateTime(2026, 12, 12);
    await demo.save();
    demo.planStartedOn = null;
    await demo.load();
    expect(demo.planStartedOn, DateTime(2026, 12, 12));
  });
}
