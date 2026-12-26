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

  test('d1226-1 고른 기간이 지나야 끝난 것으로 본다', () {
    demo.planPeriodFrom = DateTime(2026, 12, 1);
    for (final (period, day, ended) in [('일주일', 7, false), ('일주일', 8, true), ('한 달', 30, false), ('한 달', 31, true)]) {
      demo.planPeriod = period;
      demo.dateOverride = DateTime(2026, 12, day);
      expect(demo.planPeriodEnded, ended, reason: '$period $day일');
    }
    demo.switchRole('trainer');
    expect(demo.planPeriodEnded, isFalse);
  });

  testWidgets('d1226-1 기간이 지나면 식단·운동 탭에서 알리고, 한 번 더 하면 새 기간을 센다', (tester) async {
    final from = demo.planPeriodFrom = DateTime(demo.today.year, demo.today.month, demo.today.day - 7);
    final used = demo.aiUsed;
    await openApp(tester, tab: 1);
    expect(findText('일주일이 지났어요. 새로 만들까요?'), findsOneWidget);
    demo.update(() => demo.tab = 2);
    await tester.pumpAndSettle();
    expect(findText(demo.todayWorkout.items.first.name), findsOneWidget, reason: '루틴은 그대로 보인다');
    await tester.tap(findText('한 번 더 하기'));
    await tester.pumpAndSettle();
    expect(findText('일주일이 지났어요. 새로 만들까요?'), findsNothing);
    expect((demo.planPeriodFrom, demo.aiUsed), (demo.today, used));
    await tester.tap(findText('되돌리기'));
    await tester.pumpAndSettle();
    expect(demo.planPeriodFrom, from);
    await tester.tap(findText('새로 만들기'));
    await tester.pumpAndSettle();
    expect(findText('기간 선택'), findsOneWidget);
    await tester.tap(findText('한 달'));
    await tester.pumpAndSettle();
    await tester.tap(findText('식단·운동 루틴 만들기'));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect((demo.planPeriodFrom, demo.planPeriod, demo.aiUsed), (demo.today, '한 달', used + 1));
  });

  testWidgets('d1226-1 안전 때문에 새로 만들 때는 그 띠만 보인다', (tester) async {
    demo.planPeriodFrom = DateTime(2026, 11, 1);
    demo.planOutdated = true;
    await openApp(tester, tab: 1);
    expect(findTextContaining('안전을 위해 새로 만들어 주세요'), findsOneWidget);
    expect(findTextContaining('지났어요. 새로 만들까요?'), findsNothing);
  });

  test('d1226-1 기간은 앱을 다시 켜도 남고, 예전 버전에서 만든 것은 오늘부터 센다', () async {
    demo.planPeriodFrom = DateTime(2026, 11, 20);
    demo.planPeriod = '한 달';
    await demo.save();
    demo.planPeriodFrom = null;
    demo.planPeriod = '일주일';
    await demo.load();
    expect((demo.planPeriodFrom, demo.planPeriod), (DateTime(2026, 11, 20), '한 달'));
    (await SharedPreferences.getInstance()).remove('planPeriodFrom');
    await demo.load();
    expect(demo.planPeriodFrom, demo.today);
  });
}
