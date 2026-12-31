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

  testWidgets('#2 손으로 고친 수업 요일은 그 주에만 쓰고, 다른 주는 예약을 따른다', (tester) async {
    final booking = PtBooking(member: '김지아', start: DateTime(2026, 12, 17, 10), requestedAt: DateTime(2026, 12, 7), status: PtStatus.approved);
    demo.ptBookings.add(booking);
    addTearDown(() => demo.ptBookings.remove(booking));
    final now = routineWeek(next: false), next = routineWeek(next: true);
    final booked = demo.bookedWeekdays('김지아', next);
    expect(booked, contains(DateTime.thursday));
    await open(tester, Routes.routineWrite);
    await tester.tap(find.widgetWithText(ChoiceChip, '김지아'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, '아직 몰라요'));
    await tester.pumpAndSettle();
    if (!demo.routinePrefsOf('김지아').classDaysOf(now, demo.bookedWeekdays('김지아', now)).undecided) {
      await tester.tap(find.widgetWithText(ChoiceChip, '아직 몰라요'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.widgetWithText(ChoiceChip, '화'));
    await tester.pumpAndSettle();
    await demo.save();
    demo.resetRoutines();
    await demo.load();
    final prefs = demo.routinePrefsOf('김지아');
    expect(prefs.classDaysOf(now, const {}).days, {DateTime.tuesday});
    expect(prefs.classDaysOf(next, booked), (days: booked, undecided: false));
    // 지난 주에 고친 것과, 주 없이 저장된 예전 값은 버린다
    prefs.classDays[DateTime(2026, 11, 30)] = (days: {1}, undecided: false);
    expect(RoutinePrefs.fromJson(prefs.toJson().cast()).classDays.keys, [now]);
    expect(RoutinePrefs.fromJson({...prefs.toJson()..remove('weekDays'), 'classDays': [1], 'undecided': false}).classDays, isEmpty);
  });

  testWidgets('#3 고른 수업 부위와 날짜는 그 수업에만 쓴다', (tester) async {
    addTearDown(() => dateOverride = DateTime(2026, 12, 7));
    demo.ptBookings.removeWhere((b) => b.member == '김지아');
    addTearDown(demo.resetPt);
    ClassInput input(DateTime d) =>
        ClassInput.of(member: '김지아', logs: demo.logsOf('김지아'), prefs: demo.routinePrefsOf('김지아'), mine: demo.classPrefsOf('김지아'), date: d);
    final day = DateTime(2026, 12, 9);
    demo.classPrefsOf('김지아').date = day;
    final other = classParts.keys.firstWhere((p) => p != '고루' && p != input(day).partName);
    await open(tester, Routes.classWrite);
    await tester.tap(find.widgetWithText(ChoiceChip, '김지아'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, other));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, other));
    await tester.pumpAndSettle();
    expect((input(day).partName, input(day).autoPart), (other, false));
    expect(input(DateTime(2026, 12, 18)).autoPart, isTrue);
    final back = ClassPrefs.fromJson(demo.classPrefsOf('김지아').toJson().cast());
    expect((back.date, back.partOn(day)), (day, other));
    // 앱을 켜 둔 채 날이 지나면 화면도 지난 날짜를 쓰지 않는다
    dateOverride = DateTime(2026, 12, 10);
    demo.update(() {});
    await tester.pumpAndSettle();
    expect(demo.classPrefsOf('김지아').date, isNull);
    await tester.drag(find.byType(ListView).last, const Offset(0, 5000));
    await tester.pumpAndSettle();
    expect(findTextContaining('12월 10일'), findsOneWidget);
    // 부위만 저장된 예전 값은 이어 쓰지 않는다
    expect(ClassPrefs.fromJson({...ClassPrefs().toJson(), 'part': '하체+어깨'}).part, isNull);
  });

  testWidgets('#4 다른 주에 적은 공지는 알려 주고 바로 지울 수 있다', (tester) async {
    await open(tester, Routes.routineWrite);
    await tester.enterText(find.byType(TextFormField).first, '금요일은 11시부터');
    await tester.pumpAndSettle();
    expect(findText('지난번에 적은 공지예요'), findsNothing);
    await demo.save();
    demo.resetRoutines();
    await demo.load();
    expect(demo.routineNoticeWeek, routineWeek(next: false));
    await tester.tap(findText('다음 주'));
    await tester.pumpAndSettle();
    expect(findText('지난번에 적은 공지예요'), findsOneWidget);
    await tester.tap(findText('지우기'));
    await tester.pumpAndSettle();
    expect(demo.routineNotice, '');
    expect(find.text('금요일은 11시부터'), findsNothing);
    expect(findText('지난번에 적은 공지예요'), findsNothing);
    await tester.tap(find.text('되돌리기'));
    await tester.pumpAndSettle();
    expect(find.text('금요일은 11시부터'), findsOneWidget);
    expect(findText('지난번에 적은 공지예요'), findsOneWidget);
    // 이 주에 맞게 고치면 안내가 사라진다
    await tester.enterText(find.byType(TextFormField).first, '토요일은 쉬어요');
    await tester.pumpAndSettle();
    expect(findText('지난번에 적은 공지예요'), findsNothing);
  });
}
