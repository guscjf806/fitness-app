import 'dart:convert';

import 'package:fitness_app/data/mock_data.dart';
import 'package:fitness_app/logic/pt_class.dart';
import 'package:fitness_app/logic/pt_routine.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/services/pt_writer_service.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 리뷰·디자인 리뷰 12/30: 개인운동·수업루틴 짜기. 오늘은 12월 7일 월요일
void main() {
  final real = writeRoutine, realClass = writeClassRoutine;
  var calls = 0;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.switchRole('trainer');
    demo.sentLogs.clear();
    demo.resetRoutines();
    calls = 0;
    writeRoutine = (req) async {
      calls++;
      return {
        'days': [
          for (final d in req['days'] as List) {'id': d['id'], 'part': '', 'groups': [[0], [1], [2], [3]]},
        ],
        'reason': '이유',
      };
    };
    writeClassRoutine = (req) async => {'groups': [[0]], 'reason': '이유'};
  });
  tearDown(() {
    writeRoutine = real;
    writeClassRoutine = realClass;
  });

  Future<void> open(WidgetTester tester, String route, {double scale = 1}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
    demoNavigatorKey.currentState!.pushNamed(route);
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    ScaffoldMessenger.maybeOf(tester.element(find.byType(Scaffold).last))?.removeCurrentSnackBar();
    await tester.pumpAndSettle();
    if (f.evaluate().isEmpty) {
      await tester.scrollUntilVisible(f, 200, scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first);
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(f.first);
    await tester.pumpAndSettle();
    await tester.tap(f.first);
    await tester.pumpAndSettle();
  }

  Future<PtRoutine> make(WidgetTester tester) async {
    await open(tester, Routes.routineWrite);
    await tap(tester, find.widgetWithText(ChoiceChip, '김지아'));
    await tap(tester, findText('김지아 회원님 루틴 짜기'));
    return demo.routineDrafts['김지아']!.values.single;
  }

  testWidgets('짠 뒤에 불편한 부위를 바꾸면 알리고, 보내기 전에 묻는다', (tester) async {
    await make(tester);
    expect(findTextContaining('바뀌었어요'), findsNothing);
    demo.update(() => demo.routinePrefsOf('김지아').pains.add('무릎'));
    await tester.pumpAndSettle();
    expect(findText('불편한 부위가 바뀌었어요. 다시 짜 주세요'), findsOneWidget);
    await tap(tester, findText('김지아 회원님께 보내기'));
    await tap(tester, findText('다시 볼게요'));
    expect(demo.sentRoutines, isEmpty);
    await tap(tester, findText('김지아 회원님께 보내기'));
    await tap(tester, findText('그래도 보내기'));
    expect(demo.sentRoutines['김지아'], isNotEmpty);
    // 도로 빼면 안내도 사라진다
    demo.update(() => demo.routinePrefsOf('김지아').pains.clear());
    await tester.pumpAndSettle();
    expect(findTextContaining('바뀌었어요'), findsNothing);
  });

  testWidgets('다시 열어도 루틴과 설정이 남고, 로그아웃하면 지운다', (tester) async {
    final r = await make(tester);
    demo.update(() {
      demo.sentRoutines['김지아'] = {r.week: r};
      demo.routinePrefsOf('김지아')..pains.add('허리')..classDays[r.week] = (days: {2, 4}, undecided: false);
      demo.classPrefsOf('김지아').before = 14;
      demo.classRoutines['김지아'] = ClassRoutine(date: todayDate, nth: 15, items: const [ClassItem('레그 익스텐션', isNew: true)], basis: const {basisPains: ''});
      demo.routineNotice = '토요일은 쉬어요';
    });
    await demo.save();
    final before = kakaoRoutineText('김지아', r);
    demo.resetRoutines();
    await demo.load();
    final back = demo.routineDrafts['김지아']!.values.single;
    expect(kakaoRoutineText('김지아', back), before);
    expect(back.classParts, r.classParts);
    expect(identical(back, demo.sentRoutines['김지아']!.values.single), isTrue, reason: '고치지 않은 루틴은 보낸 것으로 본다');
    expect(demo.routinePrefsOf('김지아').pains, {'허리'});
    expect(demo.routinePrefsOf('김지아').classDays[r.week]!.days, {2, 4});
    expect(demo.classPrefsOf('김지아').before, 14);
    expect(demo.classRoutines['김지아']!.items.single.isNew, isTrue);
    expect(demo.routineNotice, '토요일은 쉬어요');
    demo.clearAccountData();
    await demo.save();
    await demo.load();
    expect(demo.routineDrafts, isEmpty);
    expect(demo.routinePrefsOf('김지아').pains, isEmpty);
  });

  testWidgets('회원에게는 다음 주 루틴을 받아도 이번 주 것이 먼저 펼쳐진다', (tester) async {
    PtRoutine week(bool next, String name) {
      final monday = routineWeek(next: next);
      return PtRoutine(week: monday, days: [RoutineDay(monday, [LogItem(name, '20kg', '10회', 4)])]);
    }

    final now = week(false, '스쿼트'), next = week(true, '랫 풀다운');
    demo.switchRole('member');
    demo.ptView = '개인운동';
    demo.sentRoutines[demo.memberName] = {next.week: next, now.week: now};
    demo.tab = 3;
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
    if (findTextContaining('이번 주 · ').evaluate().isEmpty) {
      for (var i = 0; i < 5 && findTextContaining('이번 주 · ').evaluate().isEmpty; i++) {
        demo.update(() => demo.tab = i);
        await tester.pumpAndSettle();
      }
    }
    expect(findTextContaining('이번 주 · 12월 7일'), findsOneWidget);
    expect(findText('스쿼트'), findsOneWidget);
    expect(findTextContaining('다음 주 · 12월 14일'), findsOneWidget);
    expect(findText('랫 풀다운'), findsNothing);
    demo.switchRole('trainer');
  });

  testWidgets('공지는 AI를 다시 부르지 않고 짠 루틴에 바로 붙인다', (tester) async {
    final r = await make(tester);
    expect(calls, 1);
    demo.update(() => demo.routineNotice = '금요일은 6시까지');
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, 5000));
    await tester.pumpAndSettle();
    await tap(tester, findText('짠 루틴의 공지 바꾸기'));
    final now = demo.routineDrafts['김지아']!.values.single;
    expect(now.notice, '금요일은 6시까지');
    expect(now.days, r.days);
    expect(calls, 1);
    expect(findText('짠 루틴의 공지 바꾸기'), findsNothing);
  });

  test("'확인해 주세요'는 운동을 고치면 따라 바뀌고, 저장했다 읽어도 같다 (디자인 #2, #5)", () {
    final one = ClassRoutine(date: todayDate, nth: 3, items: const [ClassItem('레그 익스텐션', isNew: true)], facts: const ClassFacts(newMin: 1, newMax: 2, last: {'x'}, before: ['수업 부위: 등+어깨 (3분할 순서로 골랐어요)']));
    expect(one.checks, contains('운동이 1개뿐이에요'));
    var four = one;
    for (final n in ['랫 풀다운', '레그 컬', '시티드 로우']) {
      four = four.add(ClassItem(n));
    }
    expect(four.checks, ['수업 부위: 등+어깨 (3분할 순서로 골랐어요)']);
    expect(four.replace(0, null).checks, contains('새 운동이 없어요'));
    expect(ClassRoutine.fromJson(jsonDecode(jsonEncode(one.toJson())) as Map<String, dynamic>).checks, one.checks);

    LogItem item(String n) => LogItem(n, '20kg', '10회', 4);
    final day = RoutineDay(todayDate, [item('스쿼트')]);
    final r = PtRoutine(week: todayDate, days: [day], facts: const RoutineFacts(notes: ['그대로']));
    expect(r.checks, ['월요일은 1종목뿐이에요', '그대로']);
    expect(r.copyWith(days: [day.add(item('레그 컬')).add(item('랫 풀다운')).add(item('시티드 로우'))]).checks, ['그대로']);
    expect(PtRoutine.fromJson(jsonDecode(jsonEncode(r.toJson())) as Map<String, dynamic>).checks, r.checks);
  });

  testWidgets('다 짠 뒤에는 다시 짜기로 바뀐다 (디자인 #1)', (tester) async {
    await make(tester);
    expect(findText('김지아 회원님 루틴 짜기'), findsNothing);
    await tap(tester, findText('김지아 회원님 루틴 다시 짜기'));
    expect(calls, 2);
  });
}
