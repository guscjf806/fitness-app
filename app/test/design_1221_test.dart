import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/state/workout_session.dart';
import 'package:fitness_app/theme/app_theme.dart';
import 'package:fitness_app/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 디자인 리뷰 12/21
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.logout();
    demo.switchRole('user');
  });
  tearDown(() {
    demo.logout();
    demo.dateOverride = DateTime(2026, 12, 7);
    demo.todayOverride = 0;
  });

  Future<void> openWorkout(WidgetTester tester, {double textScale = 1}) async {
    tester.view.physicalSize = const Size(1080, 3600);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    demo.tab = 2;
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
  }

  WorkoutSession running() => WorkoutSession([
        SessionExercise('케이블 크로스오버', '8~12개', 2),
        SessionExercise('벤치프레스', '8~12개', 2),
      ], atHome: false);

  ButtonKind kindOf(WidgetTester tester, String label) =>
      tester.widgetList<AppButton>(find.byType(AppButton)).singleWhere((b) => b.label == label).kind;

  testWidgets('#1 완료하면 운동 추가가 사라지고, 완료를 취소하면 다시 보인다', (tester) async {
    await openWorkout(tester);
    Finder add() => find.byWidgetPredicate((w) => w is AppButton && w.label == '+ 운동 추가', skipOffstage: false);
    await tester.scrollUntilVisible(add(), 200, scrollable: find.byType(Scrollable).first);
    expect(add(), findsOneWidget);
    demo.update(demo.markWorkoutDone);
    await tester.pumpAndSettle();
    expect(add(), findsNothing);
    demo.update(demo.unmarkWorkoutDone);
    await tester.pumpAndSettle();
    expect(add(), findsOneWidget);
  });

  testWidgets('#2·#3 순서 창의 지금 운동은 진한 청록이고 이름은 낱말 단위로 끊는다', (tester) async {
    await openWorkout(tester, textScale: 2);
    demo.session = running();
    demoNavigatorKey.currentState!.pushNamed(Routes.session);
    await tester.pumpAndSettle();
    await tester.tap(findText('목록·순서'));
    await tester.pumpAndSettle();
    final tile = tester.widgetList<ListTile>(find.byType(ListTile)).firstWhere((t) => t.selected);
    expect(tile.selectedColor, AppColors.primaryDark);
    expect(tile.title, isA<WordText>());
    expect(tester.takeException(), isNull);
  });

  testWidgets("#4 예시 루틴이면 '운동 시작'은 연한 버튼, 하던 운동이 있거나 만든 뒤에는 진한 버튼", (tester) async {
    demo.planMade = false;
    await openWorkout(tester);
    expect(kindOf(tester, '식단·운동 루틴 만들기'), ButtonKind.primary);
    expect(kindOf(tester, '운동 시작'), ButtonKind.soft);
    demo.update(() => demo.session = running());
    await tester.pumpAndSettle();
    expect(kindOf(tester, '이어서 하기'), ButtonKind.primary);
    demo.update(() {
      demo.session = null;
      demo.planMade = true;
    });
    await tester.pumpAndSettle();
    expect(kindOf(tester, '운동 시작'), ButtonKind.primary);
  });

  testWidgets("#5 시작 전 요일 칩에 '시작 전'을 쓴다", (tester) async {
    demo.dateOverride = DateTime(2026, 12, 10); // 목요일
    demo.todayOverride = 3;
    demo.planStartedOn = DateTime(2026, 12, 10);
    await openWorkout(tester, textScale: 2);
    expect(find.descendant(of: find.byType(DayChips), matching: findText('시작 전')), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });
}
