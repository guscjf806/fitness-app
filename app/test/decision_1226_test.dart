import 'package:fitness_app/data/mock_stats.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/widgets/charts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 결정 d1225-1 몸무게 그래프 숨기기, d1226-1 식단·루틴 기간이 끝났을 때
void main() {
  final savedDate = demo.dateOverride;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.logout();
    demo.switchRole('user');
  });
  tearDown(() {
    demo.dateOverride = savedDate;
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

  testWidgets('d1225-1 몸무게 그래프를 숨기면 한 줄만 남고, 다시 볼 수 있다', (tester) async {
    demo.weightLogs = exampleWeightLogs(demo.today);
    await openApp(tester);
    demoNavigatorKey.currentState!.pushNamed(Routes.records);
    await tester.pumpAndSettle();
    await tester.tap(findText('통계'));
    await tester.pumpAndSettle();
    final hide = find.bySemanticsLabel('몸무게 변화 숨기기'), show = find.bySemanticsLabel('몸무게 변화 보기');
    await tester.dragUntilVisible(hide, find.byType(Scrollable).last, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(find.byType(TrendLine), findsOneWidget);
    await tester.tap(hide);
    await tester.pumpAndSettle();
    expect(find.byType(TrendLine), findsNothing);
    expect(findText('72kg'), findsNothing);
    expect(findText('몸무게 변화'), findsOneWidget);
    await tester.tap(show);
    await tester.pumpAndSettle();
    expect(find.byType(TrendLine), findsOneWidget);
  });

  test('d1225-1 숨긴 것은 앱을 다시 켜도 그대로이고, 로그아웃하면 처음으로 돌아간다', () async {
    demo.hideWeightChart = true;
    await demo.save();
    demo.hideWeightChart = false;
    await demo.load();
    expect(demo.hideWeightChart, isTrue);
    demo.logout();
    expect(demo.hideWeightChart, isFalse);
  });
}
