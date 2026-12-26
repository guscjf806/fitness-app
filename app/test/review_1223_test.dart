import 'package:fitness_app/data/food_prices.dart';
import 'package:fitness_app/logic/meal_cost.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/screens/onboarding/body_info.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/widgets/stale_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 사용자 리뷰 12/23과 결정 d1219-1·d1220-1
void main() {
  final now = DateTime.now();
  final yesterday = DateTime(now.year, now.month, now.day - 1, 23, 30);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.logout();
    demo.switchRole('user');
    resetStaleSessionAsk();
    foodPrices
      ..clear()
      ..addAll(foodPriceSnapshot);
  });
  tearDown(() {
    demo.logout();
    demo.stateDay = DateTime.now();
    demo.dateOverride = DateTime(2026, 12, 7);
    demo.todayOverride = 0;
  });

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
    await tester.ensureVisible(findText(text).last);
    await tester.pumpAndSettle();
    await tester.tap(findText(text).last);
    await tester.pumpAndSettle();
  }

  testWidgets('#1 로그아웃하면 이 폰의 기록이 지워진다고 알린다', (tester) async {
    await openApp(tester, tab: 4);
    await tester.scrollUntilVisible(findText('로그아웃'), 200, scrollable: find.byType(Scrollable).first);
    await tap(tester, '로그아웃');
    expect(findTextContaining('로그아웃하면 지워지고 되돌릴 수 없어요'), findsOneWidget);
    expect(findTextContaining('계정에 그대로'), findsNothing);
    await tap(tester, '그만두기');
    expect(demo.isGuest, isFalse);
  });

  testWidgets('#2 예산을 고르기 전에 지금 금액과 가장 저렴한 금액이 보이고, 간식 선택에 따라 바뀐다', (tester) async {
    await openApp(tester, tab: 1);
    await tap(tester, '예산에 맞춰 짜기');
    String line(bool snack) =>
        '지금 식단은 일주일에 ${demo.weekCostWith(snack: snack).text}, 가장 저렴하게 바꾸면 약 ${formatWon(demo.minWeekCost(snack: snack))}이에요.';
    expect(line(true), isNot(line(false)));
    expect(findText(line(true)), findsOneWidget);
    await tap(tester, '아니요');
    expect(findText(line(false)), findsOneWidget);
  });

  testWidgets('#3 예산을 쓸 때만 더 비싼 대체 음식에 얼마나 더 드는지 붙는다', (tester) async {
    demo.todayOverride = 0;
    await openApp(tester, tab: 1);
    expect(findTextContaining('더 들어요'), findsNothing);
    demo.update(() => demo.weeklyBudget = 1000000); // 바꾸지 않아도 되는 넉넉한 예산
    await tester.pumpAndSettle();
    final diff = foodCost('소고기 우둔살', 130)! - foodCost('닭가슴살', 170)!;
    expect(findText('없으면 → 소고기 우둔살 130g · 약 ${formatWon(diff)} 더 들어요'), findsOneWidget);
    // 값이 비슷하거나 싸면 붙이지 않는다
    expect(foodCost('호두', 15)! - foodCost('아몬드', 15)!, lessThan(50));
    expect(findText('없으면 → 호두 15g'), findsOneWidget);
  });

  group('#4 자정이 지나 완료한 어제 운동을 되돌리면', () {
    VoidCallback finish() {
      demo.update(() {
        demo.checked.addAll(['벤치프레스', '바벨 스쿼트']);
        demo.addedExercises.add('푸시업');
        demo.checkedAdded.add('푸시업');
        demo.eatenMeals.add('점심');
      });
      demo.stateDay = yesterday;
      final undo = demo.finishPastDay();
      expect(demo.didWorkoutOn(yesterday), isTrue);
      expect(demo.checked, isEmpty);
      return undo;
    }

    test('체크·추가한 운동·먹은 끼니가 어제 상태로 돌아오고, 다시 완료하면 또 어제 기록이다', () {
      finish()();
      expect(demo.didWorkoutOn(yesterday), isFalse);
      expect(demo.checked, {'벤치프레스', '바벨 스쿼트'});
      expect(demo.addedExercises, ['푸시업']);
      expect(demo.checkedAdded, {'푸시업'});
      expect(demo.eatenMeals, {'점심'});
      expect(demo.dayChanged, isTrue);
      demo.finishPastDay();
      expect(demo.didWorkoutOn(yesterday), isTrue);
      expect(demo.dayChanged, isFalse);
    });

    test('그사이 오늘 운동을 체크했으면 오늘 체크는 그대로 둔다', () {
      final undo = finish();
      demo.update(() => demo.checked.add('랫 풀다운'));
      undo();
      expect(demo.didWorkoutOn(yesterday), isFalse);
      expect(demo.checked, {'랫 풀다운'});
      expect(demo.dayChanged, isFalse);
    });
  });

  testWidgets('결정 d1219-1 깜빡한 운동은 어제 칸에서만 완료로 표시하고 되돌릴 수 있다', (tester) async {
    demo.dateOverride = DateTime(2026, 12, 8); // 화요일
    demo.todayOverride = 1;
    demo.daysPerWeek = '6일';
    await openApp(tester, tab: 2);
    expect(findText('어제 운동 완료로 표시'), findsNothing);
    await tap(tester, '수');
    expect(findText('어제 운동 완료로 표시'), findsNothing);
    expect(findTextContaining('오늘(화)과 어제(월) 루틴에서만'), findsOneWidget);
    await tap(tester, '월');
    await tap(tester, '어제 운동 완료로 표시');
    expect(demo.didWorkoutOn(DateTime(2026, 12, 7)), isTrue);
    expect(demo.workoutDone, isFalse);
    expect(findText('어제 운동 완료'), findsOneWidget);
    await tap(tester, '되돌리기');
    expect(demo.didWorkoutOn(DateTime(2026, 12, 7)), isFalse);
    await tap(tester, '어제 운동 완료로 표시');
    await tap(tester, '완료 취소');
    expect(demo.didWorkoutOn(DateTime(2026, 12, 7)), isFalse);
  });

  test('결정 d1219-1 월요일의 어제는 일요일이고, 루틴을 만들기 전 날은 표시하지 않는다', () {
    demo.dateOverride = DateTime(2026, 12, 7); // 월요일
    demo.todayOverride = 0;
    expect(demo.yesterdayIndex, 6);
    expect(demo.canMarkYesterday, isTrue);
    demo.planStartedOn = DateTime(2026, 12, 7);
    expect(demo.canMarkYesterday, isFalse);
  });

  group('결정 d1220-1 PT 코드를 연결하면', () {
    Future<void> connect(WidgetTester tester) async {
      await openApp(tester);
      demoNavigatorKey.currentState!.pushNamed(Routes.ptCode);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '482915');
      await tester.pumpAndSettle();
      // 식단 공유는 연결하기 전에 알린다 (결정 d1129-1)
      expect(findTextContaining('선생님이 내 식단 기록'), findsOneWidget);
      await tap(tester, '연결하기');
      expect(demo.role, 'member');
    }

    testWidgets('몸 정보가 없는 새 회원은 바로 몸 정보 적기로, 뒤로 가면 운동일지', (tester) async {
      demo.planMade = false;
      await connect(tester);
      expect(find.byType(BodyInfoScreen), findsOneWidget);
      expect(findText('PT 회원으로 연결됐어요. 이어서 몸 정보를 적어 주세요'), findsOneWidget, reason: '디자인 리뷰 12/24 #5');
      demoNavigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(demo.tab, 3);
    });

    testWidgets('이미 적은 회원은 지금처럼 운동일지로', (tester) async {
      await connect(tester);
      expect(find.byType(BodyInfoScreen), findsNothing);
      expect(findTextContaining('선생님이 내 식단 기록을 볼 수 있어요'), findsOneWidget);
      expect(demo.tab, 3);
    });
  });
}
