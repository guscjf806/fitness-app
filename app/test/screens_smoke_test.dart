import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'finders.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 역할마다 모든 탭과 하위 화면이 오류 없이 열리고, 주요 흐름이 기획대로 이어지는지 확인한다.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.switchRole('guest');
    demo
      ..calorieCalculated = false
      ..consented = false
      ..failMode = '정상'
      ..aiUsed = 2
      ..mealPosts.removeWhere((p) => p.isToday)
      ..age = '30'
      ..goal = '감량'
      ..painAreas = []
      ..weightLogs = []
      ..session = null
      ..workoutDone = false
      ..addedExercises.clear()
      ..checkedAdded.clear()
      ..checked.clear();
  });

  /// 폰 크기 화면 + '동작 줄이기' (동작 그림이 멈춰 있어야 화면이 안정된다)
  Future<void> start(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const FitnessApp());
  }

  Future<void> open(WidgetTester tester, String route, {Object? args}) async {
    demoNavigatorKey.currentState!.pushNamed(route, arguments: args);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(tester.takeException(), isNull, reason: route);
    demoNavigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.dragUntilVisible(findText(text), find.byType(Scrollable).last, const Offset(0, -300));
    await tester.ensureVisible(findText(text));
    await tester.pumpAndSettle();
    await tester.tap(findText(text));
    await tester.pumpAndSettle();
  }

  testWidgets('비회원 화면 S01~S06', (tester) async {
    await start(tester);
    for (final r in [Routes.body, Routes.condition, Routes.condition2, Routes.result, Routes.login, Routes.consent, Routes.generate]) {
      await open(tester, r);
    }
  });

  for (final role in ['user', 'member', 'trainer']) {
    testWidgets('$role: 탭 5개와 하위 화면', (tester) async {
      await start(tester);
      demo.switchRole(role);
      await tester.pumpAndSettle();
      for (var i = 0; i < 5; i++) {
        demo.update(() => demo.tab = i);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$role tab $i');
      }
      await open(tester, Routes.mealPost);
      await open(tester, Routes.mealReply, args: 0);
      await open(tester, Routes.logDetail, args: 0);
      await open(tester, Routes.ptCode);
      await open(tester, Routes.subscribe);
      await open(tester, Routes.logWrite, args: '김지아');
      await open(tester, Routes.records);
      await open(tester, Routes.exercisePick);
      await open(tester, Routes.exerciseDetail, args: 'squat');
      await open(tester, Routes.exerciseDetail, args: 'TRX 로우 (직접 추가)');
    });
  }

  testWidgets('리뷰 11/04 #7 시작 화면에서 로그인하다 동의를 취소하면 이전 화면으로, 다시 열면 시작 화면', (tester) async {
    await start(tester);
    demo.consented = false;
    await tapText(tester, '로그인');
    await tapText(tester, '카카오로 시작하기');
    expect(demo.entered, isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(findText('나가면 이전 화면으로 돌아가고 로그인이 취소돼요. 계정은 그대로 남아요.'), findsOneWidget);
    await tapText(tester, '로그인 취소');
    expect(demo.isGuest, isTrue);
    expect(demo.entered, isFalse);
  });

  testWidgets('게스트로 시작하면 탭을 둘러보고, 저장 기능은 로그인 안내가 뜬다', (tester) async {
    await start(tester);
    await tester.tap(findText('로그인 없이 둘러보기'));
    await tester.pumpAndSettle();
    expect(demo.isGuest, isTrue);
    expect(demo.entered, isTrue, reason: '다시 열면 바로 탭으로 들어가야 한다');
    expect(findText('로그인 없이 둘러보는 중'), findsOneWidget);
    for (var i = 0; i < 5; i++) {
      demo.update(() => demo.tab = i);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'guest tab $i');
    }
    demo.update(() => demo.tab = 2);
    await tester.pumpAndSettle();
    await tapText(tester, '기록 없이 완료 체크만 하기');
    expect(findText('로그인이 필요해요'), findsOneWidget);
    expect(demo.workoutDone, isFalse);
  });

  testWidgets('게스트: 칼로리 계산 → 식단·운동 루틴 만들기 → 로그인 → 동의 → 기간 선택', (tester) async {
    await start(tester);
    await tester.tap(findText('로그인 없이 둘러보기'));
    await tester.pumpAndSettle();

    await tapText(tester, '내 칼로리 계산하기');
    await tapText(tester, '다음'); // S02
    await tapText(tester, '다음'); // S03
    await tester.tap(findText('무릎'));
    await tester.pumpAndSettle();
    expect(findTextContaining('의사와 먼저 상담'), findsOneWidget);
    await tapText(tester, '결과 보기'); // S03-2
    expect(findText('하루에 쓰는 칼로리'), findsOneWidget);
    expect(findText('감량 목표 칼로리'), findsOneWidget);

    await tapText(tester, '식단·운동 루틴 만들기');
    expect(findText('로그인이 필요해요'), findsOneWidget);
    await tester.tap(findText('로그인하기'));
    await tester.pumpAndSettle();
    await tester.tap(findText('카카오로 시작하기'));
    await tester.pumpAndSettle();

    // S05-1 동의: 필수를 다 체크해야 시작할 수 있다
    expect(findText('시작하기 전에'), findsOneWidget);
    await tapText(tester, '동의하고 시작하기');
    expect(demo.consented, isFalse);
    await tapText(tester, '전체 동의 (선택 항목 포함)');
    await tapText(tester, '동의하고 시작하기');
    expect(demo.consented, isTrue);
    expect(findText('기간 선택'), findsOneWidget);
    expect(findTextContaining('조심할 부위: 무릎'), findsOneWidget);
  });

  testWidgets('리뷰 10/29 #1: 동의 화면에서 뒤로 가면 로그인이 취소되어 동의를 건너뛸 수 없다', (tester) async {
    await start(tester);
    await tapText(tester, '로그인');
    await tapText(tester, '카카오로 시작하기');
    expect(findText('시작하기 전에'), findsOneWidget);
    await tester.binding.handlePopRoute(); // 휴대폰 뒤로 가기
    await tester.pumpAndSettle();
    expect(findText('동의하지 않으면 로그인이 취소돼요'), findsOneWidget);
    await tapText(tester, '로그인 취소');
    expect(demo.isGuest, isTrue);
    expect(demo.consented, isFalse);
    expect(findText('시작하기 전에'), findsNothing);
  });

  testWidgets('1번: 만 14세 미만은 넘어가지 못하고, 청소년 감량은 −10%로 계산한다', (tester) async {
    await start(tester);
    await tapText(tester, '내 칼로리 계산하기');
    await tester.enterText(find.widgetWithText(TextFormField, '나이 (만)'), '13');
    await tester.pumpAndSettle();
    await tapText(tester, '다음');
    expect(findText('몸 정보'), findsOneWidget, reason: '13세는 다음으로 못 간다');
    expect(findTextContaining('만 14세 미만은'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, '나이 (만)'), '16');
    await tester.pumpAndSettle();
    expect(findTextContaining('성장기에는'), findsOneWidget);
    // 앞에서 뜬 안내 토스트가 '다음' 버튼을 가리지 않게 닫는다
    ScaffoldMessenger.of(tester.element(findText('몸 정보'))).removeCurrentSnackBar();
    await tester.pumpAndSettle();
    await tapText(tester, '다음');
    expect(findText('운동 강도와 조건'), findsOneWidget);
  });

  testWidgets('5번: 몸무게를 기록하면 목표 칼로리 변화와 새 루틴 만들기를 보여 준다', (tester) async {
    await start(tester);
    demo.switchRole('user');
    await tester.pumpAndSettle();
    await tapText(tester, '이번 주 몸무게 기록');
    await tester.enterText(find.byType(TextField).last, '62');
    await tester.tap(findText('기록하기'));
    await tester.pumpAndSettle();
    expect(findTextContaining('목표 칼로리가'), findsOneWidget);
    expect(findText('새 식단·운동 루틴 만들기'), findsOneWidget);
    expect(demo.weightLogs.single.kg, 62);
  });

  testWidgets('5번: 칼로리가 조금만 바뀌면 결과 창 없이 알림 띠로 알린다 (사용자 요청 2026-12-10)', (tester) async {
    await start(tester);
    demo.switchRole('user');
    await tester.pumpAndSettle();
    await tapText(tester, '이번 주 몸무게 기록');
    await tester.enterText(find.byType(TextField).last, demo.weight);
    await tester.tap(findText('기록하기'));
    await tester.pumpAndSettle();
    expect(findText('닫기'), findsNothing);
    expect(findTextContaining('이번 주 몸무게를 기록했어요 · 목표 칼로리는'), findsOneWidget);
  });

  testWidgets('6번: 운동 추가하기에서 고른 운동이 오늘 루틴에 들어간다', (tester) async {
    await start(tester);
    demo.switchRole('user');
    demo.update(() => demo.tab = 2);
    await tester.pumpAndSettle();
    await tapText(tester, '+ 운동 추가');
    expect(findText('운동 추가하기'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '버피');
    await tester.pumpAndSettle();
    await tester.tap(findTextContaining('전신 · 맨몸')); // 검색창에도 '버피'가 있어서 목록 줄의 설명을 누른다
    await tester.pumpAndSettle();
    await tester.tap(findText('추가 완료 (1)'));
    await tester.pumpAndSettle();
    expect(demo.addedExercises, contains('버피'));

    // 직접 추가한 운동도 빼고 되돌릴 수 있다 (리뷰 10/30 #2)
    await tester.ensureVisible(find.byTooltip('버피 빼기'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('버피 빼기'));
    await tester.pumpAndSettle();
    expect(demo.addedExercises, isNot(contains('버피')));
    await tester.tap(findText('되돌리기'));
    await tester.pumpAndSettle();
    expect(demo.addedExercises, contains('버피'));
  });

  testWidgets('리뷰 12/02 #3 처음 만들 때는 무료 횟수를 쓰지 않는다고 알린다', (tester) async {
    await start(tester);
    demo.switchRole('user');
    demo.update(() {
      demo.planMade = false;
      demo.planOutdated = false;
    });
    demoNavigatorKey.currentState!.pushNamed(Routes.generate);
    await tester.pumpAndSettle();
    expect(findText('처음 만드는 건 무료 횟수를 쓰지 않아요.'), findsOneWidget);
  });

  testWidgets('7번: 실패하면 다시 시도, 횟수를 다 쓰면 구독·기다리기 안내', (tester) async {
    await start(tester);
    demo.switchRole('user');
    demo.failMode = 'AI 실패';
    await tester.pumpAndSettle();
    demoNavigatorKey.currentState!.pushNamed(Routes.generate);
    await tester.pumpAndSettle();
    await tester.tap(findText('식단·운동 루틴 생성하기'));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(findText('식단·운동 루틴을 만들지 못했어요'), findsOneWidget);

    demo.update(() => demo.failMode = '횟수 소진');
    demoNavigatorKey.currentState!.pushNamedAndRemoveUntil(Routes.result, (_) => false);
    await tester.pumpAndSettle();
    await tapText(tester, '식단·운동 루틴 만들기');
    expect(findText('이번 달 무료 횟수를 모두 썼어요'), findsOneWidget);
    expect(findText('다음 달까지 기다리기'), findsOneWidget);
  });

  /// 운동 진행 화면에는 1초마다 가는 시계가 있어서 pumpAndSettle 대신 시간을 조금씩 넘긴다
  Future<void> step(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('벤치마킹 1~5: 운동 시작 → 세트 체크와 휴식 타이머 → 대체·세트 추가 → 완료', (tester) async {
    await start(tester);
    demo.switchRole('user');
    demo.update(() => demo.tab = 2);
    await tester.pumpAndSettle();

    // 5. 루틴 요약
    expect(findTextContaining('총 4개 · 약'), findsOneWidget);

    // 1. 운동 시작
    await tapText(tester, '운동 시작');
    expect(findText('1 / 4'), findsOneWidget);
    expect(findText('벤치프레스'), findsOneWidget);

    // 2. 세트를 체크하면 휴식 타이머가 뜨고, 추천 시간은 강도 '중'의 75초(1:15)
    await tester.tap(find.byTooltip('1세트 완료'));
    await step(tester);
    expect(findText('휴식 타이머'), findsOneWidget);
    expect(findText('추천 1:15'), findsOneWidget);
    await tester.tap(findText('+ 10초'));
    await step(tester);
    await tester.tap(findText('휴식 끝내기'));
    await step(tester);
    expect(findText('휴식 타이머'), findsNothing);
    expect(demo.session!.doneSets, 1);

    // 4. 세트 추가
    await tester.dragUntilVisible(findText('+ 세트 추가'), find.byType(ListView).last, const Offset(0, -200));
    await step(tester);
    await tester.tap(findText('+ 세트 추가'));
    await step(tester);
    expect(demo.session!.items[0].sets.length, 5);

    // 3. 운동 대체: 같은 부위(가슴)만 나온다
    await tester.ensureVisible(findText('운동 대체'));
    await step(tester);
    await tester.tap(findText('운동 대체'));
    await step(tester);
    expect(findText('푸시업'), findsOneWidget);
    await tester.tap(findText('푸시업'));
    await step(tester);
    // 기록한 세트가 있으면 먼저 묻는다 (리뷰 10/28 #1)
    expect(findText('기록한 1세트가 사라져요. 바꿀까요?'), findsOneWidget);
    await tester.tap(findText('바꾸기'));
    await step(tester);
    expect(demo.session!.items[0].name, '푸시업');
    // 되돌리면 원래 운동과 기록이 돌아온다
    await tester.tap(findText('되돌리기'));
    await step(tester);
    expect(demo.session!.items[0].name, '벤치프레스');
    expect(demo.session!.items[0].sets.where((s) => s.done).length, 1);
    await tester.tap(findText('운동 대체'));
    await step(tester);
    await tester.tap(findText('푸시업'));
    await step(tester);
    await tester.tap(findText('바꾸기'));
    await step(tester);
    expect(demo.session!.items[0].name, '푸시업');

    // 다음 운동으로 넘어가 마지막에서 완료
    for (var i = 0; i < 3; i++) {
      await tester.tap(findText('다음 운동'));
      await step(tester);
    }
    await tester.tap(findText('운동 완료'));
    await step(tester);
    expect(demo.workoutDone, isFalse, reason: '푸시업으로 바꾸면서 체크가 사라져 완료할 수 없다');
    await tester.ensureVisible(find.byTooltip('1세트 완료'));
    await step(tester);
    await tester.tap(find.byTooltip('1세트 완료'));
    await step(tester);
    await tester.tap(findText('휴식 끝내기')); // 세트를 마치면 휴식 타이머가 먼저 뜬다
    await step(tester);
    await tester.tap(findText('운동 완료'));
    await step(tester);
    // 결정 d1028-partial-finish: 일부만 했으면 묻고, 한 운동만 체크한다
    expect(findTextContaining('이대로 끝낼까요?'), findsOneWidget);
    await tester.tap(findText('이대로 끝내기'));
    await step(tester);
    expect(demo.workoutDone, isTrue);
    expect(demo.checked.length, lessThan(demo.week[0].items.length));
  });
  testWidgets('리뷰 11/03 #1·#2·#7: 지키기권·로그아웃은 한 번 묻고, PT 코드는 숫자 6자리여야 연결된다', (tester) async {
    await start(tester);
    demo.switchRole('user');
    demo.freezesLeft = 1;
    await tester.pumpAndSettle();

    // 결정 d1103-1: 지키기권은 자동으로 쓰여서 누르는 버튼이 없다
    demoNavigatorKey.currentState!.pushNamed(Routes.records);
    await tester.pumpAndSettle();
    expect(findText('사용하기'), findsNothing);
    expect(findTextContaining('자동으로 쓰여서'), findsOneWidget);
    demoNavigatorKey.currentState!.pop();
    await tester.pumpAndSettle();

    // #7 PT 코드: 하이픈을 붙여 넣어도 숫자만 남고, 6자리가 되어야 버튼이 눌린다
    demoNavigatorKey.currentState!.pushNamed(Routes.ptCode);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '482-91');
    await tester.pump();
    expect(tester.widget<FilledButton>(find.ancestor(of: findText('연결하기'), matching: find.byType(FilledButton))).onPressed, isNull);
    await tester.enterText(find.byType(TextField), '482-915');
    await tester.pump();
    expect(tester.widget<FilledButton>(find.ancestor(of: findText('연결하기'), matching: find.byType(FilledButton))).onPressed, isNotNull);
    demoNavigatorKey.currentState!.pop();
    await tester.pumpAndSettle();

    // #2 로그아웃: 그만두면 로그인 상태 그대로
    demo.update(() => demo.tab = 4);
    await tester.pumpAndSettle();
    await tapText(tester, '로그아웃');
    expect(findText('로그아웃할까요?'), findsOneWidget);
    await tester.tap(findText('그만두기'));
    await tester.pumpAndSettle();
    expect(demo.role, 'user');
  });
}
