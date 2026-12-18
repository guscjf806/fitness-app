import 'package:fitness_app/data/mock_data.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 디자인 리뷰 12/17
void main() {
  void reset() {
    demo
      ..failMode = '정상'
      ..aiUsed = 2
      ..mealPosts.removeWhere((p) => p.isToday || p.note == '시험 기록');
    demo.eatenMeals.clear();
    demo.eatenAmounts.clear();
    demo.favorites.clear();
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.switchRole('user');
    reset();
  });
  tearDown(reset);

  Future<void> openApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
  }

  /// 기록만 한 글을 넣고 식단 탭에서 그 창을 연다
  Future<void> openRecord(WidgetTester tester, {bool today = true}) async {
    final slot = demo.todayMeals.first.title;
    demo.mealPosts.insert(0, MealPost(today ? '오늘 $slot' : '어제 $slot', '시험 기록', '', isToday: today, replied: false, recordOnly: true));
    demo.eatenMeals.add(slot);
    demo.eatenAmounts[slot] = '조금';
    await openApp(tester);
    demo.update(() => demo.tab = 1);
    await tester.pumpAndSettle();
    final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;
    await tester.scrollUntilVisible(findText('시험 기록'), 200, scrollable: page);
    await tester.tap(findText('시험 기록'));
    await tester.pumpAndSettle();
  }

  testWidgets('#1 오늘 글을 지우면 먹은 양도 빠지고, 되돌리면 함께 돌아온다', (tester) async {
    await openRecord(tester);
    final before = demo.todayEatenKcal;
    expect(before, greaterThan(0));
    await tester.tap(findText('지우기'));
    await tester.pumpAndSettle();
    expect(demo.eatenMeals, isEmpty);
    expect(demo.todayEatenKcal, 0);
    await tester.tap(find.text('되돌리기'));
    await tester.pumpAndSettle();
    expect(demo.mealPosts.first.note, '시험 기록');
    expect(demo.eatenAmount(demo.todayMeals.first.title), '조금');
    expect(demo.todayEatenKcal, before);
  });

  testWidgets('#1 지난 글을 지울 때는 오늘 먹은 양이 그대로다', (tester) async {
    await openRecord(tester, today: false);
    final before = demo.todayEatenKcal;
    await tester.tap(findText('지우기'));
    await tester.pumpAndSettle();
    expect(demo.todayEatenKcal, before);
  });

  testWidgets('#2 기록 알림은 먹은 양 창이 닫힌 뒤에 뜬다 (양을 안 골라도)', (tester) async {
    demo.aiUsed = 5;
    await openApp(tester);
    demoNavigatorKey.currentState!.pushNamed(Routes.mealPost);
    await tester.pumpAndSettle();
    final slot = demo.todayMeals.first.title;
    await tester.tap(findText(slot).first);
    await tester.enterText(find.byType(TextFormField), '시험 기록');
    await tester.pumpAndSettle();
    await tester.ensureVisible(findText('기록만 하기'));
    await tester.tap(findText('기록만 하기'));
    await tester.pumpAndSettle();
    expect(findText('$slot, 얼마나 먹었어요?'), findsOneWidget);
    expect(findTextContaining('기록했어요'), findsNothing);
    await tester.tapAt(const Offset(200, 200));
    await tester.pumpAndSettle();
    expect(findText('$slot, 얼마나 먹었어요?'), findsNothing);
    expect(findTextContaining('기록했어요'), findsOneWidget);
  });

  testWidgets('#3 횟수를 다 썼으면 답변 버튼이 옅고 이유가 보인다', (tester) async {
    demo.aiUsed = 5;
    await openRecord(tester);
    expect(findTextContaining('다 써서 지금은 답변을 받을 수 없어요'), findsOneWidget);
    final button = tester.widget<AppButton>(find.byWidgetPredicate((w) => w is AppButton && w.label == 'AI 답변 받는 방법 보기'));
    expect(button.kind, ButtonKind.soft);
    // 디자인 리뷰 12/18 #1: 다 썼으면 '· 1회'를 빼고 안내와 말을 맞춘다
    expect(findText('AI 답변 받기 · 1회'), findsNothing);
  });

  testWidgets("#3 PT 무료 회원은 '1회'가 안 붙는다", (tester) async {
    demo.switchRole('member');
    addTearDown(() => demo.switchRole('user'));
    expect(demo.ptFree, isTrue);
    await openRecord(tester);
    expect(findText('AI 답변 받기'), findsOneWidget);
    expect(findText('AI 답변 받기 · 1회'), findsNothing);
  });

  test('#4 먹은 양 칼로리 계산', () {
    expect(amountKcal(500, '다 먹음'), 500);
    expect(amountKcal(500, '조금'), lessThan(500));
  });

  test('#5 받침에 맞춰 을·를을 붙인다', () {
    expect(withObjectParticle('벤치프레스'), '벤치프레스를');
    expect(withObjectParticle('덤벨 컬'), '덤벨 컬을');
    expect(withObjectParticle('Y레이즈 (TRX)'), 'Y레이즈 (TRX)을(를)');
  });

  testWidgets('#5 즐겨찾기에서 뺀 운동을 되돌린다', (tester) async {
    await openApp(tester);
    demoNavigatorKey.currentState!.pushNamed(Routes.exercisePick);
    await tester.pumpAndSettle();
    final heart = find.byTooltip('즐겨찾기').first;
    await tester.ensureVisible(heart);
    await tester.tap(heart);
    await tester.pumpAndSettle();
    final added = {...demo.favorites};
    await tester.tap(heart);
    await tester.pumpAndSettle();
    expect(demo.favorites, isEmpty);
    await tester.tap(find.text('되돌리기'));
    await tester.pumpAndSettle();
    expect(demo.favorites, added);
  });
}
