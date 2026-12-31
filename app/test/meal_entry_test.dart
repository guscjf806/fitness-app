import 'package:fitness_app/data/food_calories.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// '먹었어요 > 직접 입력' (사용자 요청 2026-12-28)
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.logout();
    demo.switchRole('user');
  });
  tearDown(demo.logout);

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Finder button(String label) => find.byWidgetPredicate((w) => w is AppButton && w.label.replaceAll('\u00A0', ' ') == label);

  Future<void> openEntry(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(const FitnessApp());
    demo.update(() => demo.tab = 1);
    await tester.pumpAndSettle();
    await tap(tester, findText('먹었어요').first);
    await tap(tester, findText('먹었어요 · 다 먹음').first); // 한 번 누르면 바로 기록, 다시 누르면 양 고르기
    await tap(tester, button('다른 걸 먹었어요 · 직접 입력'));
  }

  testWidgets('음식을 찾아 넣고 양을 바꾸면 그 칼로리로 기록되고, 다시 열면 이어서 고친다', (tester) async {
    final slot = demo.todayMeals.first.title;
    await openEntry(tester);
    expect(findText('$slot 직접 입력'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '김치 찌개');
    await tester.pumpAndSettle();
    await tap(tester, findText('김치찌개'));
    await tester.enterText(find.byType(TextField), '계란');
    await tester.pumpAndSettle();
    await tap(tester, findText('삶은 달걀'));
    // 한 번 더 누르면 하나 더
    await tap(tester, findText('삶은 달걀'));
    expect(findText('김치찌개 1, 삶은 달걀 2'), findsOneWidget);
    expect(button('약 460 kcal로 저장'), findsOneWidget, reason: '300 + 80 × 2');
    await tester.tap(button('약 460 kcal로 저장'));
    await tester.pumpAndSettle();
    expect(demo.todayEatenKcal, 460);
    expect(findTextContaining('먹었어요 · 직접 입력 · 약 460 kcal'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    // 다시 누르면 고른 값이 보이고 음식이 남아 있다
    await tap(tester, findTextContaining('먹었어요 · 직접 입력'));
    await tap(tester, button('직접 입력 · 약 460 kcal'));
    await tap(tester, findText('양 바꾸기'));
    // 2 → 1.5로 바뀌어도 − 버튼이 제자리 (디자인 리뷰 12/28 #2)
    final minus = tester.getCenter(find.byTooltip('삶은 달걀 줄이기'));
    await tap(tester, find.byTooltip('삶은 달걀 줄이기'));
    expect(tester.getCenter(find.byTooltip('삶은 달걀 줄이기')), minus);
    await tap(tester, button('다 골랐어요'));
    expect(button('약 420 kcal로 저장'), findsOneWidget);
    // 저장하지 않고 나가면 묻고, 전 값이 남는다
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    await tester.tap(findText('버리고 나가기'));
    await tester.pumpAndSettle();
    expect(demo.todayEatenKcal, 460);
  });

  testWidgets('직접 넣은 뒤 다른 양이나 안 먹음을 눌러도 되돌릴 수 있다 (리뷰 12/28 #3)', (tester) async {
    await openEntry(tester);
    await tap(tester, findText('흰쌀밥'));
    await tap(tester, button('약 310 kcal로 저장'));
    for (final wrong in ['조금', '안 먹은 걸로']) {
      await tap(tester, findTextContaining('먹었어요 · 직접 입력'));
      await tap(tester, find.byWidgetPredicate((w) => w is AppButton && w.label.startsWith(wrong)));
      expect(demo.eatenFoods, isEmpty);
      await tester.tap(findText('되돌리기'));
      await tester.pumpAndSettle();
      expect(demo.todayEatenKcal, 310, reason: wrong);
    }
  });

  testWidgets('목록에 없는 음식은 이름과 칼로리를 직접 적는다', (tester) async {
    await openEntry(tester);
    await tester.enterText(find.byType(TextField), '엄마표 잡채');
    await tester.pumpAndSettle();
    expect(findTextContaining('목록에 없어요'), findsOneWidget);
    await tap(tester, button('목록에 없는 음식 넣기'));
    final kcal = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextFormField)).last;
    await tester.enterText(kcal, '9000');
    await tester.pumpAndSettle();
    expect(findTextContaining('5,000 사이'), findsOneWidget);
    await tester.enterText(kcal, '290');
    await tester.pumpAndSettle();
    await tester.tap(findText('넣기'));
    await tester.pumpAndSettle();
    expect(findText('엄마표 잡채 1'), findsOneWidget);
    expect(button('약 290 kcal로 저장'), findsOneWidget);
    // 창에서 다 빼면 창이 닫히고 빈 상태로 돌아간다
    await tap(tester, findText('양 바꾸기'));
    await tap(tester, find.byTooltip('엄마표 잡채 줄이기'));
    await tap(tester, find.byTooltip('엄마표 잡채 빼기'));
    expect(button('저장'), findsOneWidget);
    expect(findText('양 바꾸기'), findsNothing);
  });

  testWidgets('음식을 넣어도 목록 자리가 움직이지 않는다 (리뷰 12/28 #1)', (tester) async {
    await openEntry(tester);
    final before = tester.getTopLeft(findText('잡곡밥'));
    await tester.tap(findText('잡곡밥'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(findText('잡곡밥')), before);
    await tester.tapAt(before + const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(findText('잡곡밥 2'), findsOneWidget);
  });

  test('폰에 저장했다 불러와도 남고, 다른 양을 고르거나 되돌리면 지워진다', () async {
    final slot = demo.todayMeals.first.title, plan = demo.todayMeals.first.kcal;
    demo.setEaten(slot, customAmount, foods: const [EatenFood('김밥', '1줄', 480, count: 1.5)]);
    await demo.save();
    demo.eatenMeals.clear();
    demo.eatenAmounts.clear();
    demo.eatenFoods.clear();
    await demo.load();
    expect(demo.eatenKcal(slot, plan), 720);
    demo.setEaten(slot, '조금');
    expect(demo.eatenFoods, isEmpty);
    expect(demo.todayEatenKcal, (plan * .5).round());
    demo.setEaten(slot, customAmount, foods: const [EatenFood('김밥', '1줄', 480)]);
    demo.clearEaten(slot);
    expect(demo.eatenFoods, isEmpty);
    expect(demo.todayEatenKcal, 0);
  });

  test('흔히 쓰는 다른 이름으로도 찾는다 (리뷰 12/28 #5)', () {
    for (final q in ['공깃밥', '공기밥', '계란말이', '국밥', '돼지', '잡채', '순대 국밥']) {
      expect(searchFoods(q), isNotEmpty, reason: q);
    }
  });

  test('음식 목록: 이름이 겹치지 않고 종류와 칼로리가 맞는 범위에 있다', () {
    expect({for (final f in foodCalories) f.name}.length, foodCalories.length);
    for (final f in foodCalories) {
      expect(foodGroups, contains(f.group));
      expect(f.kcal, inInclusiveRange(5, 1000), reason: f.name);
    }
  });
}
