import 'package:fitness_app/data/food_prices.dart';
import 'package:fitness_app/data/mock_data.dart';
import 'package:fitness_app/logic/meal_cost.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/theme/app_theme.dart';
import 'package:fitness_app/widgets/common.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

void main() {
  final week = [for (var i = 0; i < 7; i++) mealDays[i % 2]];

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    foodPrices
      ..clear()
      ..addAll(foodPriceSnapshot);
    demo.logout();
    demo.switchRole('user');
  });

  test('밥은 쌀 무게로 바꿔 계산하고, 모르는 재료는 null', () {
    expect(foodCost('현미밥', 200), closeTo(foodPrices['현미']! * 0.9, 0.01));
    expect(foodCost('닭가슴살', 170), closeTo(1700, 0.01));
    foodPrices.remove('오트밀');
    expect(foodCost('오트밀', 60), isNull);
    expect(formatWon(52349), '52,300원');
  });

  test('식단에 나오는 음식은 모두 가격표로 계산된다', () {
    for (final f in mealDays.expand((d) => d).expand((m) => m.foods)) {
      expect(foodCost(f.name, f.grams), isNotNull, reason: f.name);
      expect(foodCost(f.altName, f.altGrams), isNotNull, reason: f.altName);
    }
  });

  test('예산이 넉넉하면 그대로, 모자라면 필요한 만큼만 싼 음식으로 바꾼다', () {
    double won(List<List<Meal>> w) => costOf(w.expand((d) => d)).won;
    int swaps(List<List<Meal>> w) => w.expand((d) => d).expand((m) => m.foods).where((f) => f.cheaper).length;
    final full = won(week);
    expect(identical(fitToBudget(week, full.ceil(), snack: true), week), isTrue);
    final little = fitToBudget(week, (full - 1000).round(), snack: true);
    final lowest = fitToBudget(week, 1, snack: true);
    expect(won(little), lessThanOrEqualTo(full - 1000));
    expect(swaps(little), inExclusiveRange(0, swaps(lowest)));
    expect(won(lowest), lessThan(won(little)));
    // 끼니 칼로리와 끼니 수는 그대로
    expect([for (final m in lowest[0]) m.kcal], [for (final m in week[0]) m.kcal]);
  });

  test('못 먹는 음식으로는 바꾸지 않는다', () {
    Iterable<String> names({List<String> a = const [], String note = ''}) =>
        fitToBudget(week, 1, snack: true, allergies: a, allergyNote: note).expand((d) => d).expand((m) => m.foods).map((f) => f.name);
    expect(names(), contains('고등어구이'));
    expect(names(a: ['생선']), isNot(contains('고등어구이')));
    expect(names(note: '고등어'), isNot(contains('고등어구이')));
  });

  test('금액 버튼은 모두 맞출 수 있는 금액이다 (결정 d1223-1)', () {
    for (final snack in [true, false]) {
      final choices = demo.budgetChoicesFor(snack: snack);
      expect(choices, snack ? [90000, 110000, 130000] : [70000, 90000, 100000]);
      for (final v in choices) {
        demo.weeklyBudget = v;
        demo.budgetSnack = snack;
        expect(demo.weekCost.won, lessThanOrEqualTo(v));
        expect(demo.budgetChoicesFor(snack: snack), choices, reason: '예산을 정한 뒤에도 버튼은 그대로');
      }
      demo.weeklyBudget = null;
    }
    expect(budgetChoices(80000, 80000), [90000], reason: '바꿀 재료가 없을 때');
    expect(budgetChoices(80000, 100000), [90000, 100000]);
    expect(budgetChoices(0, 0), isEmpty);
  });

  Future<void> openMeal(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 3600);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    demo.update(() => demo.tab = 1);
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
  }

  Future<void> scrollTo(WidgetTester tester, String text) => tester.scrollUntilVisible(findText(text), 200,
      scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first);

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(findText(text).last);
    await tester.pumpAndSettle();
    await tester.tap(findText(text).last);
    await tester.pumpAndSettle(const Duration(seconds: 1));
  }

  testWidgets('예산을 정하면 금액이 나오고, 끄면 처음으로 돌아간다', (tester) async {
    await openMeal(tester);
    expect(findTextContaining('재료값'), findsNothing);
    await tap(tester, '예산에 맞춰 짜기');
    await tap(tester, '이 예산으로 맞추기');
    expect(findText('일주일 식비를 골라 주세요.'), findsOneWidget);
    expect(findText('3만 원'), findsNothing, reason: '결정 d1223-1 맞출 수 없는 금액은 버튼에 없다');
    await tap(tester, '11만 원');
    expect(findTextContaining('가장 저렴한 재료로 바꿔도'), findsNothing);
    expect(findTextContaining('한 끼에 약 5,200원'), findsOneWidget);
    await tap(tester, '이 예산으로 맞추기');
    expect(demo.weeklyBudget, 110000);
    // 디자인 리뷰 12/22 #5 바꾼 음식이 있을 때만 '정리했어요'
    expect(findText('일주일 110,000원에 맞춰 식단을 정리했어요'), findsOneWidget);
    expect(findText('일주일 재료값'), findsOneWidget);
    expect(findText('예산 안에 들어와요'), findsOneWidget);
    await scrollTo(tester, '하루 재료값');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
    await tester.pumpAndSettle();

    // 3만 원이면 모자란다고 솔직하게 알린다
    await tap(tester, '일주일 재료값');
    await tap(tester, '직접 입력');
    await tester.enterText(find.byType(TextFormField), '30000');
    await tester.pumpAndSettle();
    // 디자인 리뷰 12/22 #2 고르기 전에 가장 싼 금액을 알린다
    final least = formatWon(demo.minWeekCost(snack: true));
    expect(findText('지금 식단은 가장 저렴한 재료로 바꿔도 일주일에 약 $least이 들어요.'), findsOneWidget);
    await tap(tester, '아니요');
    expect(findTextContaining('일주일에 약 ${formatWon(demo.minWeekCost(snack: false))}이 들어요'), findsOneWidget);
    await tap(tester, '예');
    await tap(tester, '이 예산으로 맞추기');
    expect(findTextContaining('예산보다 약'), findsOneWidget);
    expect(findText('예산 바꾸기'), findsNothing, reason: '디자인 리뷰 12/22 #1 카드 전체를 누른다');
    expect(findTextContaining('예산에 맞춰 바꿨어요'), findsWidgets);

    // 이미 가장 싸게 바꾼 뒤 같은 예산으로 다시 맞춰도 바꾼 음식이 있으니 '가장 저렴한 재료로 바꿨어요'
    await tap(tester, '일주일 재료값');
    await tap(tester, '이 예산으로 맞추기');
    expect(findText('가장 저렴한 재료로 바꿨어요'), findsOneWidget);
    await tap(tester, '일주일 재료값');
    await tap(tester, '예산 맞춤 끄기');
    expect(demo.weeklyBudget, isNull);
    expect(findTextContaining('재료값'), findsNothing);
    expect(findTextContaining('예산에 맞춰 바꿨어요'), findsNothing);
  });

  testWidgets('직접 적은 금액은 범위를 확인하고, 외식을 고르면 안내한다', (tester) async {
    await openMeal(tester);
    await tap(tester, '예산에 맞춰 짜기');
    await tap(tester, '직접 입력');
    await tester.enterText(find.byType(TextFormField), '500');
    await tap(tester, '이 예산으로 맞추기');
    expect(findTextContaining('10,000원~1,000,000원'), findsOneWidget);
    // 디자인 리뷰 12/23 #1 적는 중에는 경고하지 않는다
    expect(findTextContaining('가장 저렴한 재료로 바꿔도'), findsNothing);
    await tester.enterText(find.byType(TextFormField), '6');
    await tester.pumpAndSettle();
    expect(findTextContaining('가장 저렴한 재료로 바꿔도'), findsNothing);
    await tester.enterText(find.byType(TextFormField), '60000');
    await tester.pumpAndSettle();
    expect(findTextContaining('가장 저렴한 재료로 바꿔도'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '85000');
    await tester.pumpAndSettle();
    expect(findTextContaining('외식·배달 가격은 준비 중'), findsNothing);
    await tap(tester, '외식·배달');
    expect(findTextContaining('외식·배달 가격은 준비 중'), findsOneWidget);
    await tap(tester, '아니요');
    await tap(tester, '이 예산으로 맞추기');
    expect(demo.weeklyBudget, 85000);
    await scrollTo(tester, '하루 재료값 (간식 빼고)');
  });

  testWidgets('간식을 빼서 금액 버튼이 바뀌어도 고른 금액은 남는다 (결정 d1223-1)', (tester) async {
    await openMeal(tester);
    await tap(tester, '예산에 맞춰 짜기');
    await tap(tester, '13만 원');
    await tap(tester, '아니요');
    expect(findText('13만 원'), findsNothing);
    expect(find.widgetWithText(TextFormField, '130000'), findsOneWidget);
    await tap(tester, '예');
    expect(find.byType(TextFormField), findsNothing);
    await tap(tester, '이 예산으로 맞추기');
    expect(demo.weeklyBudget, 130000);
  });

  testWidgets('가격을 모르는 재료가 있으면 예산 안이라고 말하지 않는다', (tester) async {
    foodPrices.remove('두부');
    demo.weeklyBudget = 1000000;
    await openMeal(tester);
    expect(findText('가격을 모르는 재료 1개는 뺐어요'), findsOneWidget);
    expect(findText('예산 안에 들어와요'), findsNothing);
  });

  testWidgets('큰 글씨에서 고르지 않고 누르면 오류 글이 보이는 자리로 올라간다 (디자인 리뷰 12/23 #2)', (tester) async {
    await openMeal(tester);
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tap(tester, '예산에 맞춰 짜기');
    await tap(tester, '이 예산으로 맞추기');
    expect(findText('일주일 식비를 골라 주세요.').hitTestable(), findsOneWidget);
  });

  testWidgets('컴퓨터 브라우저에서도 칩 줄이 붙지 않는다 (디자인 리뷰 12/23 #4)', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SizedBox(
          width: 120,
          child: ChipWrap([for (final t in ['견과류', '밀가루']) SelectChip(t, selected: false, onSelected: (_) {})]),
        ),
      ),
    ));
    for (final chip in find.byType(SelectChip).evaluate()) {
      expect(chip.size!.height, greaterThanOrEqualTo(48));
    }
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('이미 예산 안이면 바꾼 것 없이 그렇다고 알린다 (디자인 리뷰 12/22 #5)', (tester) async {
    await openMeal(tester);
    await tap(tester, '예산에 맞춰 짜기');
    await tap(tester, '직접 입력');
    await tester.enterText(find.byType(TextFormField), '500000');
    await tester.pumpAndSettle();
    await tap(tester, '이 예산으로 맞추기');
    expect(findText('지금 식단이 이미 예산 안에 들어와요'), findsOneWidget);
  });

  testWidgets('비회원과 아직 예시 식단인 회원에게는 묻지 않는다', (tester) async {
    demo.planMade = false;
    await openMeal(tester);
    expect(findText('예산에 맞춰 짜기'), findsNothing);
    demo.update(() => demo.role = 'guest');
    await tester.pumpAndSettle();
    expect(findText('예산에 맞춰 짜기'), findsNothing);
  });

  test('예산은 앱을 다시 켜도 남는다', () async {
    demo.weeklyBudget = 70000;
    demo.budgetEating = '섞어서';
    demo.budgetSnack = false;
    await demo.save();
    demo.weeklyBudget = null;
    demo.budgetEating = '집밥';
    demo.budgetSnack = true;
    await demo.load();
    expect((demo.weeklyBudget, demo.budgetEating, demo.budgetSnack), (70000, '섞어서', false));
  });
}
