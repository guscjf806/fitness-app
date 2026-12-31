import 'package:fitness_app/logic/format.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/state/workout_session.dart';
import 'package:fitness_app/theme/app_theme.dart';
import 'package:fitness_app/widgets/weight_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 디자인 리뷰 12/31
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> open(WidgetTester tester, {double scale = 1}) async {
    tester.platformDispatcher
      ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true)
      ..textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 860);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const FitnessApp());
    demo.switchRole('user');
    demoNavigatorKey.currentState!.pushNamedAndRemoveUntil(Routes.main, (_) => false);
    await tester.pumpAndSettle();
  }

  testWidgets('#1 #2 몸무게 ± 버튼은 30~250일 때만 나오고, 고쳐 적으면 오류가 사라진다', (tester) async {
    await open(tester);
    demo.weight = '72';
    demo.weightLogs = [];
    showWeightSheet(demoNavigatorKey.currentContext!);
    await tester.pumpAndSettle();
    expect(find.text('+0.5'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '7');
    await tester.pumpAndSettle();
    expect(find.text('+0.5'), findsNothing);
    await tester.tap(findText('기록하기'));
    await tester.pumpAndSettle();
    expect(findTextContaining('사이로 입력해 주세요'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '71');
    await tester.pumpAndSettle();
    expect(findTextContaining('사이로 입력해 주세요'), findsNothing);
    expect(find.text('+0.5'), findsOneWidget);
  });

  testWidgets('#3 #5 완료한 세트의 무게는 검은 글씨, 위쪽 막대는 48 높이로 누른다', (tester) async {
    await open(tester);
    addTearDown(() => demo.session = null);
    demo.session = WorkoutSession([SessionExercise('벤치프레스', '8~12개', 2)..prefillKg('40'), SessionExercise('랫 풀다운', '8~12개', 2)], atHome: false);
    demoNavigatorKey.currentState!.pushNamed(Routes.session);
    await tester.pumpAndSettle();
    List<Color?> colors() => [for (final f in tester.widgetList<TextField>(find.widgetWithText(TextField, '40'))) f.style?.color];
    expect(colors(), [AppColors.textSub, AppColors.textSub]);
    final set = demo.session!.items.first.sets;
    demo.session!.items.first.sets.first.done = true;
    demo.update(() {});
    await tester.tap(find.byTooltip('2세트 완료'));
    await tester.pumpAndSettle();
    expect(colors(), [null, null]);
    expect(set.every((s) => s.kg == '40'), isTrue);
    expect(findText('회색은 지난번 무게예요.'), findsNothing);
    final bar = find.descendant(of: find.bySemanticsLabel(RegExp('^2번째 랫 풀다운')), matching: find.byType(InkWell));
    expect(tester.getSize(bar).height, 48);
  });

  testWidgets('#4 큰 글씨에서는 추정값 안내가 버튼 위에 따로 나온다', (tester) async {
    for (final scale in [1.0, 2.0]) {
      await open(tester, scale: scale);
      demo.update(() => demo.tab = 1);
      await tester.pumpAndSettle();
      final note = tester.getRect(findText('양·칼로리는 AI 추정값')), button = tester.getRect(findText('대체 음식 보기'));
      expect(note.bottom <= button.top, scale == 2, reason: '$scale배');
    }
    demo.update(() => demo.tab = 0);
  });

  test('#6 칼로리는 쉼표를 넣고 단위와 붙여 쓴다', () => expect(kcalText(2120), '2,120\u00A0kcal'));
}
