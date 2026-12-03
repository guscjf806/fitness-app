import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/state/workout_session.dart';
import 'package:fitness_app/widgets/common.dart';
import 'package:fitness_app/widgets/exercise_figure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 디자인 리뷰 12/03: 폭 360px, 큰 글씨
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.switchRole('user');
  });

  Future<void> open(WidgetTester tester, double scale, String route, {Object? arguments}) async {
    tester.view.physicalSize = const Size(360 * 3, 760 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
    demoNavigatorKey.currentState!.pushNamed(route, arguments: arguments);
    await tester.pumpAndSettle();
  }

  testWidgets('#1 글씨 2배에서 운동 대체 시트의 이름은 단어로 줄바꿈하고 장비는 이름 아래', (tester) async {
    demo.session = WorkoutSession([SessionExercise('벤치프레스', '8~12개', 3)], atHome: false);
    addTearDown(() => demo.session = null);
    await open(tester, 2.0, Routes.session);
    // 큰 글씨에서는 칩이 아래 고정 버튼에 가려질 수 있어 칩을 직접 누른다
    tester.widget<ActionChip>(find.widgetWithText(ActionChip, '운동 대체')).onPressed!();
    await tester.pumpAndSettle();
    expect(findText('운동 대체'), findsNWidgets(2), reason: '시트가 열림');
    expect(tester.takeException(), isNull);
    // 시트 안의 운동 줄: 이름은 WordText, 장비는 이름 아래
    final rows = find.ancestor(of: find.byType(ExerciseFigureView), matching: find.byType(LineRow));
    expect(rows, findsWidgets);
    final first = rows.first;
    final name = tester.getRect(find.descendant(of: first, matching: find.byType(WordText)).first);
    final equip = tester.getRect(find.descendant(of: first, matching: find.byType(Muted)).first);
    expect(equip.top, greaterThanOrEqualTo(name.bottom - 1), reason: '장비는 이름 아래');
  });
}
