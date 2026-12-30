import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/state/workout_session.dart';
import 'package:fitness_app/widgets/common.dart';
import 'package:fitness_app/widgets/weight_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 옆으로 밀기·버튼으로 숫자 맞추기 (2026-12-29)
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> open(WidgetTester tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    tester.view.physicalSize = const Size(1200, 2600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const FitnessApp());
    demo.switchRole('user');
    demoNavigatorKey.currentState!.pushNamedAndRemoveUntil(Routes.main, (_) => false);
    await tester.pumpAndSettle();
  }

  testWidgets('운동 중에 옆으로 밀거나 막대를 누르면 종목이 바뀐다', (tester) async {
    await open(tester);
    addTearDown(() => demo.session = null);
    demo.session = WorkoutSession([SessionExercise('벤치프레스', '8~12개', 2), SessionExercise('랫 풀다운', '8~12개', 2)], atHome: false);
    demoNavigatorKey.currentState!.pushNamed(Routes.session);
    await tester.pumpAndSettle();
    expect(findText('벤치프레스'), findsOneWidget);
    await tester.fling(findText('벤치프레스'), const Offset(-250, 0), 1200);
    await tester.pumpAndSettle();
    expect(findText('랫 풀다운'), findsOneWidget);
    // 천천히 밀어도 넘어간다
    await tester.timedDrag(findText('랫 풀다운'), const Offset(150, 0), const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(findText('벤치프레스'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp('^2번째 랫 풀다운')));
    await tester.pumpAndSettle();
    expect(findText('랫 풀다운'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp('^1번째 벤치프레스')));
    await tester.pumpAndSettle();
    expect(findText('벤치프레스'), findsOneWidget);
  });

  testWidgets('몸무게는 키보드 없이 버튼으로 맞춘다', (tester) async {
    await open(tester);
    demo.weight = '72';
    demo.weightLogs = [];
    showWeightSheet(demoNavigatorKey.currentContext!);
    await tester.pumpAndSettle();
    await tester.tap(find.text('+0.5'));
    await tester.tap(find.text('−0.1'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '72.4'), findsOneWidget);
  });

  testWidgets('화면 아래 그래프는 한 번에 내려도 보일 때 다 차오른다', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    var grown = -1.0;
    await tester.pumpWidget(MaterialApp(
      home: ListView(controller: scroll, children: [
        const SizedBox(height: 700),
        GrowIn(builder: (t) {
          grown = t;
          return const SizedBox(height: 100);
        }),
        const SizedBox(height: 1000),
      ]),
    ));
    await tester.pumpAndSettle();
    expect(grown, 0, reason: '아직 화면 아래에 있다');
    scroll.jumpTo(400);
    await tester.pumpAndSettle();
    expect(grown, 1);
  });
}
