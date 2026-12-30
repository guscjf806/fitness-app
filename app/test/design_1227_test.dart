import 'package:fitness_app/data/mock_stats.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/screens/records_charts.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/theme/app_theme.dart';
import 'package:fitness_app/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 디자인 리뷰 12/27
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.logout();
    demo.switchRole('user');
  });
  tearDown(() {
    demo.todayOverride = 0;
    demo.logout();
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

  ButtonKind kind(WidgetTester tester, String label) =>
      tester.widgetList<AppButton>(find.byType(AppButton)).singleWhere((b) => b.label == label).kind;

  testWidgets('#1 운동 시작이 보일 때는 기간 끝 띠의 버튼을 연하게 둔다', (tester) async {
    demo.planPeriodFrom = DateTime(demo.today.year, demo.today.month, demo.today.day - 7);
    await openApp(tester, tab: 1);
    expect(kind(tester, '새로 만들기'), ButtonKind.primary);
    demo.update(() => demo.tab = 2);
    await tester.pumpAndSettle();
    expect(findText('운동 시작'), findsOneWidget);
    expect((kind(tester, '새로 만들기'), kind(tester, '한 번 더 하기')), (ButtonKind.soft, ButtonKind.quiet));
    demo.update(() => demo.workoutDone = true);
    await tester.pumpAndSettle();
    expect(kind(tester, '새로 만들기'), ButtonKind.primary);
  });

  testWidgets('#2 큰 글씨에서 버튼 글이 두 줄이어도 위아래 여백이 남고, 보통 글씨의 높이는 그대로다', (tester) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final (scale, selected) in [(1.0, false), (2.0, false), (2.0, true)]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: Center(child: SizedBox(width: 144, child: AppButton('한 번 더 하기', selected: selected, onPressed: () {})))),
      ));
      await tester.pumpAndSettle();
      final button = tester.getRect(find.byType(FilledButton)), text = tester.getRect(findText('한 번 더 하기'));
      if (scale == 1.0) expect(button.height, 50);
      expect(text.top - button.top, greaterThanOrEqualTo(6));
      expect(button.bottom - text.bottom, greaterThanOrEqualTo(6));
    }
  });

  testWidgets('#3 몸 정보 오류 글은 아래 칸보다 자기 칸에 가깝다', (tester) async {
    demo.logout();
    await openApp(tester);
    demoNavigatorKey.currentState!.pushNamed(Routes.body);
    await tester.pumpAndSettle();
    await tester.ensureVisible(findText('다음'));
    await tester.tap(findText('다음'));
    await tester.pumpAndSettle();
    final error = findTextContaining('키는 ');
    await tester.ensureVisible(error);
    await tester.pumpAndSettle();
    final gap = tester.getRect(find.widgetWithText(TextFormField, '나이 (만)')).top - tester.getRect(error).bottom;
    expect(gap, greaterThanOrEqualTo(AppSpace.m + AppSpace.s));
  });

  testWidgets('#4 몸무게 변화 제목과 숨기기가 같은 높이이고 오른쪽 끝에 붙는다', (tester) async {
    demo.weightLogs = exampleWeightLogs(demo.today);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: const Scaffold(body: SingleChildScrollView(child: WeightTrendCard()))));
    await tester.pumpAndSettle();
    final button = tester.getRect(find.byType(TextButton).first);
    final label = tester.getRect(findText('숨기기'));
    expect(label.right, button.right);
    expect(button.height, greaterThanOrEqualTo(48));
    expect(tester.getRect(findText('몸무게 변화')).center.dy, closeTo(button.center.dy, 1));
  });

  testWidgets('#5 근육량·체지방 칸도 예시가 보이고, 잘 모르겠음을 고르면 숨긴다', (tester) async {
    demo.logout();
    await openApp(tester);
    demoNavigatorKey.currentState!.pushNamed(Routes.body);
    await tester.pumpAndSettle();
    expect(findText('예: 25'), findsOneWidget);
    expect(findText('예: 15'), findsOneWidget);
    demo.update(() => demo.bodyFatUnit = '%');
    await tester.pumpAndSettle();
    expect(findText('예: 25'), findsNWidgets(2));
    demo.update(() => demo.muscleUnknown = demo.bodyFatUnknown = true);
    await tester.pumpAndSettle();
    expect(findText('예: 25'), findsNothing);
  });
}
